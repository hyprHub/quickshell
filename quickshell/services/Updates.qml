pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var repo: []
    property var aur: []
    property bool busy: false
    property bool ready: false

    readonly property int count: root.repo.length + root.aur.length
    readonly property var all: root.repo.concat(root.aur)

    signal appeared(int count)

    function upgrade() {
        const cmd = "if command -v yay >/dev/null 2>&1; then yay -Syu; elif command -v paru >/dev/null 2>&1; then paru -Syu; else sudo pacman -Syu; fi";
        Quickshell.execDetached(["kitty", "--class", "hyprhub-shell-update", "--title", "System Update", "sh", "-c", cmd + "; echo; echo 'Press Enter to close...'; read -r"]);
    }

    function refresh() {
        if (root.busy)
            return;
        root.busy = true;
        repoCheck.running = true;
    }

    function parse(text) {
        const list = [];
        for (const line of text.trim().split("\n")) {
            const t = line.trim();
            if (t === "")
                continue;
            const parts = t.split(/\s+/);
            list.push({
                name: parts[0],
                from: parts[1] || "",
                to: parts[3] || ""
            });
        }
        return list;
    }

    Process {
        id: repoCheck
        command: ["checkupdates"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.repo = root.parse(text);
                aurCheck.running = true;
            }
        }
        onExited: (code) => {
            if (code === 2)
                root.repo = [];
        }
    }

    Process {
        id: aurCheck
        command: ["sh", "-c",
                  "if command -v yay >/dev/null 2>&1; then yay -Qua 2>/dev/null; elif command -v paru >/dev/null 2>&1; then paru -Qua 2>/dev/null; fi || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const before = root.ready ? root.count : -1;
                root.aur = root.parse(text);
                root.busy = false;

                if (!root.ready) {
                    root.ready = true;
                    return;
                }
                if (root.count > before && root.count > 0)
                    root.appeared(root.count);
            }
        }
    }

    Component.onCompleted: root.refresh()

    Timer {
        interval: 45 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
