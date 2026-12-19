pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool active: false
    property int temp: 3200
    property string backend: ""
    readonly property real overlayOpacity: root.active && root.backend === ""
        ? Math.max(0.08, Math.min(0.32, (5500 - root.temp) / 10000))
        : 0

    signal toggled(bool active)

    function toggle() {
        root.setActive(!root.active);
    }

    function setActive(on) {
        const next = !!on;
        if (root.active === next)
            return;
        root.active = next;
        root.applyBackend();
        root.save();
        root.toggled(root.active);
    }

    function setTemp(k) {
        const v = Math.round(Math.max(2200, Math.min(5500, Number(k) || 3200)));
        if (root.temp === v)
            return;
        root.temp = v;
        if (root.active && root.backend !== "") {
            filterProc.running = false;
            root.applyBackend();
        }
        root.save();
    }

    function applyBackend() {
        if (!root.active) {
            filterProc.running = false;
            return;
        }
        if (root.backend === "hyprsunset") {
            filterProc.command = ["hyprsunset", "-t", String(root.temp)];
            filterProc.running = true;
        } else if (root.backend === "wlsunset") {
            filterProc.command = ["wlsunset", "-T", String(Math.min(6500, root.temp + 1)), "-t", String(root.temp)];
            filterProc.running = true;
        }
    }

    Process {
        id: probe
        running: true
        command: ["sh", "-c", "command -v hyprsunset >/dev/null 2>&1 && echo hyprsunset || (command -v wlsunset >/dev/null 2>&1 && echo wlsunset)"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.backend = this.text.trim();
                if (root.active)
                    root.applyBackend();
            }
        }
    }

    Process {
        id: filterProc
        onExited: exitCode => {
            if (exitCode !== 0 && root.active)
                root.backend = "";
        }
    }

    Timer {
        id: flush
        interval: 250
        onTriggered: {
            store.active = root.active;
            store.temp = root.temp;
            stateFile.writeAdapter();
        }
    }

    function save() {
        flush.restart();
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("night-read.json")
        onLoaded: {
            if (typeof store.temp === "number" && isFinite(store.temp))
                root.temp = Math.round(Math.max(2200, Math.min(5500, store.temp)));
            if (typeof store.active === "boolean") {
                root.active = store.active;
                if (root.active)
                    root.applyBackend();
            }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                root.save();
        }
        JsonAdapter {
            id: store
            property bool active: false
            property int temp: 3200
        }
    }
}
