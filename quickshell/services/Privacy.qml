pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
Singleton {
    id: root
    property var entries: []
    property var status: ({mic:"checking",camera:"checking",location:"checking",pipewire:"checking"})
    property double sampledAt: 0
    property bool watching: true
    readonly property bool stale: sampledAt === 0 || clock.now - sampledAt > 15000
    readonly property bool uncertain: root.stale || status.mic === "unavailable" || status.camera === "unavailable" || status.camera === "partial" || status.location === "unavailable" || status.location === "partial" || status.pipewire === "unavailable"
    readonly property bool mic: entries.some(x => x.kind === "mic")
    readonly property bool camera: entries.some(x => x.kind === "camera")
    readonly property bool location: entries.some(x => x.kind === "location")
    readonly property bool active: mic || camera || location
    function refresh() { if (!probe.running) probe.running = true; }
    function markUnavailable() {
        root.status = ({mic:"unavailable",camera:"unavailable",location:"unavailable",pipewire:"unavailable"});
    }
    function apply(text) {
        try {
            const data = JSON.parse(text);
            if (data.schema !== 1 || !Array.isArray(data.entries) || !data.status || typeof data.sampledAt !== "number") throw new Error("Invalid sample");
            root.entries = data.entries.filter(x => x && ["mic","camera","location"].indexOf(x.kind) >= 0 && typeof x.app === "string");
            root.status = data.status;
            root.sampledAt = data.sampledAt;
        } catch(e) { root.markUnavailable(); }
    }
    Timer { id: clock; property double now: Date.now(); interval: 2500; repeat: true; running: root.watching; triggeredOnStart: true; onTriggered: { now=Date.now(); root.refresh(); } }
    Process {
        id: probe
        command: ["python3", Quickshell.shellPath("scripts/privacy_probe.py")]
        stdout: StdioCollector { onStreamFinished: root.apply(this.text) }
        onExited: exitCode => { if (exitCode !== 0) root.markUnavailable(); }
    }
}
