pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    property int users: 0
    function acquire() { root.users++; }
    function release() { root.users = Math.max(0, root.users - 1); }
    property var seen: ({})
    property var recent: []
    property bool ready: false

    readonly property int keep: 8
    readonly property int ttl: 20000

    readonly property bool active: root.recent.length > 0
    readonly property int count: root.recent.length

    readonly property string label: {
        if (root.recent.length === 0) return "";
        const last = root.recent[root.recent.length - 1];
        return last.proc + " → " + last.host;
    }

    readonly property string tooltip: {
        if (root.recent.length === 0) return "";
        let out = I18n.t("net.outbound");
        for (let i = root.recent.length - 1; i >= 0; i--) {
            const e = root.recent[i];
            out += "\n" + e.proc + "  →  " + e.host + ":" + e.port;
        }
        return out;
    }

    Process {
        id: probe
        command: ["python3", Quickshell.shellPath("scripts/desktop_tools.py"), "outbound"]

        stdout: StdioCollector {
            onStreamFinished: {
                const now = Date.now();
                const lines = this.text.split("\n");
                const fresh = [];
                const live = {};

                for (const line of lines) {
                    if (line.trim() === "") continue;
                    const parts = line.split("\t");
                    if (parts.length < 3) continue;

                    const key = parts[0] + "|" + parts[1];
                    live[key] = now;
                    if (root.seen[key] !== undefined) continue;
                    root.seen[key] = now;

                    if (!root.ready) continue;

                    fresh.push({ proc: parts[0], host: parts[1],
                                 port: parts[2], at: now });
                }

                root.seen = live;
                root.ready = true;

                if (fresh.length > 0) {
                    let list = root.recent.concat(fresh);
                    if (list.length > root.keep)
                        list = list.slice(list.length - root.keep);
                    root.recent = list;
                }
            }
        }
    }

    Timer {
        interval: 6000
        running: Prefs.outboundEnabled && root.users > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: probe.running = true
    }

    Timer {
        interval: 1000
        running: root.recent.length > 0
        repeat: true
        onTriggered: {
            const now = Date.now();
            const list = root.recent.filter(e => now - e.at < root.ttl);
            if (list.length !== root.recent.length)
                root.recent = list;
        }
    }
}
