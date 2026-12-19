pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    property bool radio: true
    property bool connected: false
    property string ssid: ""
    property int strength: 0
    property var networks: []
    property var savedSsids: []
    property bool busy: false
    property string error: ""

    function isSaved(s) {
        return root.savedSsids.indexOf(s) !== -1;
    }

    property string linkRate: ""

    property bool primedLink: false
    property bool primedRadio: false

    onConnectedChanged: {
        if (!root.primedLink)
            return;
        if (root.connected) Sfx.netConnect();
        else Sfx.netDisconnect();
    }

    onRadioChanged: {
        if (!root.primedRadio)
            return;
        if (root.radio) Sfx.radioOn();
        else Sfx.radioOff();
    }

    property string iface: ""
    property bool sampling: false
    property int holders: 0

    function hold()    { root.holders++; }
    function release() { root.holders = Math.max(0, root.holders - 1); }

    readonly property bool counting: root.sampling || root.holders > 0
    property real rxRate: 0
    property real txRate: 0

    function human(bytes) {
        // Transfer units are protocol labels, not UI translations. This keeps
        // rates correct even before the locale table is initialized.
        const rate = Math.max(0, Number(bytes) || 0);
        if (rate >= 1048576) return (rate / 1048576).toFixed(1) + " MB/s";
        if (rate >= 1024) return Math.round(rate / 1024) + " KB/s";
        return Math.round(rate) + " B/s";
    }

    readonly property string glyph: {
        if (!radio) return "󰤮";
        if (!connected) return "󰤯";
        if (strength >= 75) return "󰤨";
        if (strength >= 50) return "󰤥";
        if (strength >= 25) return "󰤢";
        return "󰤟";
    }

    function fields(line) {
        const out = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length) { cur += line[++i]; continue; }
            if (line[i] === ":") { out.push(cur); cur = ""; continue; }
            cur += line[i];
        }
        out.push(cur);
        return out;
    }

    Process {
        id: scan
        command: ["env", "LC_ALL=C", "nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL,SECURITY,RATE", "device", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = Object.create(null);
                const list = [];
                let active = null;

                for (const line of text.trim().split("\n")) {
                    if (line === "") continue;
                    const f = root.fields(line);
                    if (f.length < 4) continue;
                    const entry = {
                        active: f[0] === "yes",
                        ssid: f[1],
                        strength: parseInt(f[2]) || 0,
                        secured: f[3].trim() !== "",
                        saved: root.isSaved(f[1])
                    };
                    if (entry.ssid === "") continue;
                    if (entry.active) {
                        active = entry;
                        root.linkRate = f.length > 4 ? f[4].trim() : "";
                    }
                    if (seen[entry.ssid] !== undefined) {
                        const prev = list[seen[entry.ssid]];
                        const wasActive = prev.active || entry.active;
                        if (entry.strength > prev.strength) list[seen[entry.ssid]] = entry;
                        list[seen[entry.ssid]].active = wasActive;
                        continue;
                    }
                    seen[entry.ssid] = list.length;
                    list.push(entry);
                }

                list.sort((a, b) => (b.active ? 1 : 0) - (a.active ? 1 : 0)
                                    || b.strength - a.strength);
                root.networks = list;
                root.connected = active !== null;
                root.ssid = active ? active.ssid : "";
                root.strength = active ? active.strength : 0;
                if (!root.connected) root.linkRate = "";
                root.primedLink = true;
            }
        }
    }

    Process {
        id: radioState
        command: ["env", "LC_ALL=C", "nmcli", "-t", "radio", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.radio = text.trim() === "enabled";
                root.primedRadio = true;
            }
        }
    }

    Process {
        id: savedProc
        command: ["env", "LC_ALL=C", "nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const arr = [];
                for (const line of text.trim().split("\n")) {
                    if (line === "") continue;
                    const f = root.fields(line);
                    if (f.length >= 2 && f[1] === "802-11-wireless" && f[0] !== "") {
                        arr.push(f[0]);
                    }
                }
                root.savedSsids = arr;
                for (let i = 0; i < root.networks.length; i++) {
                    root.networks[i].saved = arr.indexOf(root.networks[i].ssid) !== -1;
                }
            }
        }
    }

    function refresh() {
        radioState.running = true;
        savedProc.running = true;
        scan.running = true;
        ifaceProc.running = true;
    }

    Process {
        id: ifaceProc
        command: ["env", "LC_ALL=C", "nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.trim().split("\n")) {
                    const f = root.fields(line);
                    if (f.length >= 3 && f[1] === "wifi" && f[2] === "connected") {
                        root.iface = f[0];
                        return;
                    }
                }
                root.iface = "";
            }
        }
    }

    property real lastRx: -1
    property real lastTx: -1

    Process {
        id: traffic
        stdout: StdioCollector {
            onStreamFinished: {
                const n = text.trim().split("\n").map(v => parseFloat(v));
                if (n.length < 2 || isNaN(n[0])) return;
                if (root.lastRx >= 0) {
                    root.rxRate = Math.max(0, n[0] - root.lastRx);
                    root.txRate = Math.max(0, n[1] - root.lastTx);
                }
                root.lastRx = n[0];
                root.lastTx = n[1];
            }
        }
    }

    Timer {
        running: root.counting && root.iface !== ""
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            traffic.command = ["cat",
                "/sys/class/net/" + root.iface + "/statistics/rx_bytes",
                "/sys/class/net/" + root.iface + "/statistics/tx_bytes"];
            traffic.running = true;
        }
    }

    onIfaceChanged: {
        lastRx = -1; lastTx = -1; rxRate = 0; txRate = 0;
    }

    onCountingChanged: {
        if (!counting) {
            lastRx = -1;
            lastTx = -1;
            rxRate = 0;
            txRate = 0;
        }
    }

    Component.onCompleted: refresh()

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: monitor
        command: ["env", "LC_ALL=C", "nmcli", "monitor"]
        running: true
        stdout: SplitParser {
            onRead: debounce.restart()
        }
    }

    Timer {
        id: debounce
        interval: 700
        onTriggered: root.refresh()
    }

    Process {
        id: action
        onExited: code => {
            root.busy = false;
            root.refresh();
        }
        stderr: StdioCollector {
            onStreamFinished: root.error = text.trim()
        }
    }

    function run(cmd) {
        if (root.busy) return;
        root.error = "";
        root.busy = true;
        action.command = cmd;
        action.running = true;
    }

    function connect(ssid, password) {
        if (password && password !== "")
            root.run(["env", "LC_ALL=C", "nmcli", "device", "wifi", "connect", ssid, "password", password]);
        else
            root.run(["env", "LC_ALL=C", "nmcli", "device", "wifi", "connect", ssid]);
    }

    function disconnect() {
        if (root.ssid === "") return;
        if (root.iface !== "")
            root.run(["env", "LC_ALL=C", "nmcli", "device", "disconnect", root.iface]);
    }

    function toggleRadio() {
        root.run(["env", "LC_ALL=C", "nmcli", "radio", "wifi", root.radio ? "off" : "on"]);
    }

    function rescan() {
        root.run(["env", "LC_ALL=C", "nmcli", "device", "wifi", "rescan"]);
    }
}
