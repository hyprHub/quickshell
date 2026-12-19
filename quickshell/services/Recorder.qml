pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string statePath: Quickshell.env("XDG_RUNTIME_DIR")
        ? Quickshell.env("XDG_RUNTIME_DIR") + "/hyprhub-recording/recording.state" : ""

    property string error: ""
    property bool active: false
    property int startedAt: 0
    property string file: ""
    property int elapsed: 0

    property string monitor: ""

    readonly property string clock: {
        const m = Math.floor(elapsed / 60);
        const s = elapsed % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    FileView {
        id: state
        path: root.statePath
        watchChanges: true
        preload: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: {
            const parts = text().trim().split("\t");
            root.startedAt = parseInt(parts[0]) || 0;
            root.monitor = parts.length > 1 ? parts[1] : "";
            root.file = parts.length > 2 ? parts.slice(2).join("\t") : "";
            root.active = root.startedAt > 0;
            root.tick();
        }
        onLoadFailed: {
            root.active = false;
            root.startedAt = 0;
            root.file = "";
            root.monitor = "";
        }
    }

    function tick() {
        if (!active) return;
        elapsed = Math.max(0, Math.floor(Date.now() / 1000) - startedAt);
    }

    Timer {
        running: root.active
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: root.tick()
    }

    Process {
        id: toggle
        stdout: StdioCollector {
            onStreamFinished: {
                try { const result = JSON.parse(text); root.error = result.ok === false ? result.error : ""; }
                catch (e) { root.error = String(e); }
            }
        }
        onExited: refreshDelay.restart()
    }
    Process {
        id: query
        command: ["python3", Quickshell.shellPath("scripts/recorder.py"), "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (data.statePath) root.statePath = data.statePath;
                    root.active = data.active === true;
                    if (root.active) {
                        root.startedAt = data.startedAt || 0;
                        root.monitor = data.monitor || "";
                        root.file = data.file || "";
                        root.tick();
                    }
                    if (!root.active) { root.startedAt = 0; root.file = ""; root.monitor = ""; }
                } catch (e) { root.error = String(e); }
            }
        }
    }
    Timer { id: refreshDelay; interval: 450; onTriggered: { if (!query.running) query.running = true; state.reload(); } }
    Timer { interval: 2000; running: root.active; repeat: true; onTriggered: { if (!query.running) query.running = true; } }
    Component.onCompleted: query.running = true
    property bool recordAudio: true

    function action(name, monitor) {
        if (toggle.running) return;
        root.error = "";
        toggle.command = ["python3", Quickshell.shellPath("scripts/recorder.py"), name];
        if (monitor) toggle.command = toggle.command.concat(["--monitor", monitor]);
        if (name === "start")
            toggle.command = toggle.command.concat([root.recordAudio ? "--audio" : "--no-audio"]);
        toggle.running = true;
    }
    function start(monitor) { root.action("start", monitor || ""); }
    function stop() { root.action("stop", ""); }
}
