pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root
    property bool available: false
    property real value: 0
    property string device: ""
    property int queuedPercent: -1
    property bool initialized: false
    property double lastUserSetMs: 0
    signal requested(real value)
    readonly property string helper: Quickshell.shellPath("scripts/backlight.py")

    // Output contract: name,current,max,percent%. Never mistake max for percent.
    function parse(line) {
        const f = line.trim().split(",");
        if (f.length !== 4) return;
        const current = Number(f[1]);
        const maximum = Number(f[2]);
        const pct = Number(f[3].replace("%", ""));
        if (!Number.isFinite(current) || !Number.isFinite(maximum) || maximum <= 0
            || !Number.isFinite(pct) || pct < 0 || pct > 100) return;
        // A hardware read already in flight must not undo a user's drag.
        if (Date.now() - root.lastUserSetMs < 460) return;
        root.device = f[0];
        const observed = Math.max(0, Math.min(1, current / maximum));
        // Prefer the raw hardware fraction to rounded percentage.
        root.value = observed;
        root.available = true;
        root.initialized = true;
    }

    Process {
        id: probe
        command: [root.helper, "status"]
        stdout: StdioCollector { onStreamFinished: root.parse(text) }
        onExited: code => { if (code !== 0) root.available = false; }
    }
    Process {
        id: apply
        command: [root.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Do not snap the slider backwards while drag events are queued.
                if (root.queuedPercent < 0) root.parse(text);
            }
        }
        onExited: code => {
            if (code !== 0) root.available = false;
            if (root.queuedPercent >= 0) {
                const next = root.queuedPercent;
                root.queuedPercent = -1;
                Qt.callLater(() => root.submitPercent(next));
            } else {
                settle.restart();
            }
        }
    }
    Timer { id: settle; interval: 120; onTriggered: { if (!probe.running && !apply.running) probe.running = true; } }
    // Slow fallback for out-of-band tools; Quickshell shortcut/slider
    // updates never wait for this poll and show an instant centre OSD.
    Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: { if (!probe.running && !apply.running) probe.running = true; }
    }
    Component.onCompleted: probe.running = true

    function submitPercent(pct) {
        const clamped = Math.max(1, Math.min(100, Math.round(pct)));
        if (!root.available) {
            // A missing backlight cannot accept writes; do not pretend it did.
            if (!probe.running) probe.running = true;
            return;
        }
        root.lastUserSetMs = Date.now();
        root.value = clamped / 100;
        root.requested(root.value);  // central feedback in the same QML event turn
        if (apply.running) {
            root.queuedPercent = clamped; // Latest intent wins; no process flood.
            return;
        }
        apply.command = [root.helper, "set", String(clamped)];
        apply.running = true;
    }
    function change(delta) { root.submitPercent(root.value * 100 + delta * 100); }
    function set(fraction) { root.submitPercent(fraction * 100); }
}
