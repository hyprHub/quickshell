pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // Persisted configuration
    property bool enabled: true
    property int workMinutes: 50
    property int breakMinutes: 5
    property bool lockOnBreak: false

    // Runtime state (never persisted across reboots to prevent stale elapsed counters)
    property bool inBreak: false
    property int elapsedSec: 0
    property int breakRemainingSec: 0
    property double lastTickMs: Date.now()

    readonly property string phase: !root.enabled ? "disabled" : (root.inBreak ? "break" : "working")
    readonly property int workTotalSec: Math.max(60, root.workMinutes * 60)
    readonly property int breakTotalSec: Math.max(60, root.breakMinutes * 60)
    readonly property real progress: root.inBreak
        ? Math.max(0, Math.min(1, 1 - (root.breakRemainingSec / root.breakTotalSec)))
        : Math.max(0, Math.min(1, root.elapsedSec / root.workTotalSec))

    readonly property string elapsedClock: formatClock(root.elapsedSec)
    readonly property string workClock: formatClock(root.workTotalSec)
    readonly property string breakClock: formatClock(root.breakRemainingSec)
    readonly property int remainingWorkSec: Math.max(0, root.workTotalSec - root.elapsedSec)
    readonly property string remainingWorkClock: formatClock(root.remainingWorkSec)

    signal breakStarted(int breakMin, int workedMin)
    signal breakEnded()
    signal snoozed(int minutes)

    function formatClock(totalSeconds) {
        const s = Math.max(0, Math.floor(totalSeconds));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }

    function setEnabled(on) {
        const next = !!on;
        if (root.enabled === next) return;
        root.enabled = next;
        if (!next) {
            root.inBreak = false;
            root.breakRemainingSec = 0;
        } else {
            root.elapsedSec = 0;
            root.lastTickMs = Date.now();
        }
        root.save();
    }

    function toggle() {
        root.setEnabled(!root.enabled);
    }

    function setWorkMinutes(m) {
        const v = Math.round(Math.max(10, Math.min(180, Number(m) || 50)));
        if (root.workMinutes === v) return;
        root.workMinutes = v;
        if (root.elapsedSec > v * 60)
            root.elapsedSec = v * 60 - 1;
        root.save();
    }

    function setBreakMinutes(m) {
        const v = Math.round(Math.max(1, Math.min(20, Number(m) || 5)));
        if (root.breakMinutes === v) return;
        root.breakMinutes = v;
        if (root.inBreak && root.breakRemainingSec > v * 60)
            root.breakRemainingSec = v * 60;
        root.save();
    }

    function setLockOnBreak(on) {
        const next = !!on;
        if (root.lockOnBreak === next) return;
        root.lockOnBreak = next;
        root.save();
    }

    function resetTimer() {
        root.inBreak = false;
        root.elapsedSec = 0;
        root.breakRemainingSec = 0;
        root.lastTickMs = Date.now();
    }

    function startBreak() {
        if (!root.enabled) return;
        const workedMin = Math.max(1, Math.round(root.elapsedSec / 60));
        root.inBreak = true;
        root.breakRemainingSec = root.breakTotalSec;
        root.lastTickMs = Date.now();
        root.breakStarted(root.breakMinutes, workedMin);
        if (root.lockOnBreak) {
            Quickshell.execDetached(["sh", "-c", "command -v hyprlock >/dev/null 2>&1 && (pgrep -x hyprlock >/dev/null 2>&1 || hyprlock)"]);
        }
    }

    function skipBreak() {
        const wasBreak = root.inBreak;
        root.inBreak = false;
        root.breakRemainingSec = 0;
        root.elapsedSec = 0;
        root.lastTickMs = Date.now();
        if (wasBreak)
            root.breakEnded();
    }

    function snooze(minutes) {
        const extra = Math.round(Math.max(1, Math.min(30, Number(minutes) || 5)));
        root.inBreak = false;
        root.breakRemainingSec = 0;
        root.elapsedSec = Math.max(0, root.workTotalSec - extra * 60);
        root.lastTickMs = Date.now();
        root.snoozed(extra);
    }

    Timer {
        id: ticker
        interval: root.inBreak ? 1000 : 10000
        running: root.enabled
        repeat: true
        onTriggered: {
            const now = Date.now();
            const deltaSec = Math.round((now - root.lastTickMs) / 1000);
            root.lastTickMs = now;

            // Sleep / suspend / clock-jump guard:
            // If the gap exceeds break duration + 60s, treat it as a natural break and reset cleanly.
            const maxGap = Math.max(90, root.breakTotalSec + 60);
            if (deltaSec < 0 || deltaSec > maxGap) {
                root.inBreak = false;
                root.breakRemainingSec = 0;
                root.elapsedSec = 0;
                return;
            }

            if (root.inBreak) {
                root.breakRemainingSec = Math.max(0, root.breakRemainingSec - deltaSec);
                if (root.breakRemainingSec <= 0) {
                    root.inBreak = false;
                    root.elapsedSec = 0;
                    root.breakEnded();
                }
            } else {
                root.elapsedSec += deltaSec;
                if (root.elapsedSec >= root.workTotalSec) {
                    root.startBreak();
                }
            }
        }
    }

    Timer {
        id: flush
        interval: 250
        onTriggered: {
            store.enabled = root.enabled;
            store.workMinutes = root.workMinutes;
            store.breakMinutes = root.breakMinutes;
            store.lockOnBreak = root.lockOnBreak;
            stateFile.writeAdapter();
        }
    }

    function save() {
        flush.restart();
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("eyecare.json")
        onLoaded: {
            if (typeof store.enabled === "boolean")
                root.enabled = store.enabled;
            if (typeof store.workMinutes === "number" && isFinite(store.workMinutes))
                root.workMinutes = Math.round(Math.max(10, Math.min(180, store.workMinutes)));
            if (typeof store.breakMinutes === "number" && isFinite(store.breakMinutes))
                root.breakMinutes = Math.round(Math.max(1, Math.min(20, store.breakMinutes)));
            if (typeof store.lockOnBreak === "boolean")
                root.lockOnBreak = store.lockOnBreak;
            root.lastTickMs = Date.now();
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                root.save();
        }
        JsonAdapter {
            id: store
            property bool enabled: true
            property int workMinutes: 50
            property int breakMinutes: 5
            property bool lockOnBreak: false
        }
    }

    IpcHandler {
        target: "eyecare"
        function status(): string {
            return JSON.stringify({
                phase: root.phase,
                enabled: root.enabled,
                workMinutes: root.workMinutes,
                breakMinutes: root.breakMinutes,
                elapsedSec: root.elapsedSec,
                breakRemainingSec: root.breakRemainingSec,
                lockOnBreak: root.lockOnBreak
            });
        }
        function startBreak() { root.startBreak(); }
        function skipBreak() { root.skipBreak(); }
        function snooze(minutes: int) { root.snooze(minutes); }
        function reset() { root.resetTimer(); }
        function toggle() { root.toggle(); }
    }
}
