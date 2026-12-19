pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var monitors: []
    property bool busy: false
    property string lastError: ""
    property string mode: "extend"
    readonly property int count: monitors.length
    readonly property bool hasExternal: {
        for (let i = 0; i < monitors.length; i++) {
            const n = String(monitors[i].name || "");
            if (!n.startsWith("eDP") && !n.startsWith("LVDS"))
                return true;
        }
        return false;
    }

    function internalMonitor() {
        for (let i = 0; i < monitors.length; i++) {
            const n = String(monitors[i].name || "");
            if (n.startsWith("eDP") || n.startsWith("LVDS"))
                return monitors[i];
        }
        return monitors.length > 0 ? monitors[0] : null;
    }

    function externalMonitors() {
        const out = [];
        const base = internalMonitor();
        for (let i = 0; i < monitors.length; i++) {
            if (!base || monitors[i].name !== base.name)
                out.push(monitors[i]);
        }
        return out;
    }

    function activeCount() {
        let n = 0;
        for (let i = 0; i < monitors.length; i++) {
            if (!monitors[i].disabled)
                n++;
        }
        return n;
    }

    function refresh() {
        if (probe.running) return;
        root.lastError = "";
        probe.running = true;
    }

    function runRules(rules) {
        if (!rules || rules.length === 0) return;
        const cmds = [];
        for (let i = 0; i < rules.length; i++) {
            const r = String(rules[i]);
            if (!/^[A-Za-z0-9._,@:+x\- ]+$/.test(r)) {
                root.lastError = "Noto‘g‘ri monitor qoidasi";
                return;
            }
            cmds.push("hyprctl keyword monitor " + r);
        }
        root.busy = true;
        root.lastError = "";
        applyProc.running = false;
        applyProc.command = ["sh", "-c", cmds.join(" && ")];
        applyProc.running = true;
    }

    function applyPreset(preset) {
        const base = internalMonitor();
        const exts = externalMonitors();
        if (!base) {
            root.lastError = "Monitor topilmadi";
            return;
        }
        const bScale = base.scale && base.scale > 0 ? base.scale : 1;
        const rules = [];
        if (preset === "internal") {
            rules.push(base.name + ",preferred,0x0," + bScale);
            for (let i = 0; i < exts.length; i++)
                rules.push(exts[i].name + ",disable");
        } else if (preset === "external") {
            if (exts.length === 0) {
                root.lastError = "Tashqi HDMI monitor ulanmagan";
                return;
            }
            for (let i = 0; i < exts.length; i++) {
                const es = exts[i].scale && exts[i].scale > 0 ? exts[i].scale : 1;
                rules.push(exts[i].name + ",preferred,auto," + es);
            }
            rules.push(base.name + ",disable");
        } else if (preset === "extend") {
            rules.push(base.name + ",preferred,0x0," + bScale);
            for (let i = 0; i < exts.length; i++) {
                const es = exts[i].scale && exts[i].scale > 0 ? exts[i].scale : 1;
                rules.push(exts[i].name + ",preferred,auto-right," + es);
            }
        } else if (preset === "mirror") {
            if (exts.length === 0) {
                root.lastError = "Tashqi HDMI monitor ulanmagan";
                return;
            }
            rules.push(base.name + ",preferred,0x0," + bScale);
            for (let i = 0; i < exts.length; i++) {
                rules.push(exts[i].name + ",preferred,auto,1,mirror," + base.name);
            }
        } else {
            return;
        }
        root.mode = preset;
        root.runRules(rules);
    }

    function toggleMonitor(name, currentlyDisabled, scaleVal) {
        const sc = scaleVal && scaleVal > 0 ? scaleVal : 1;
        if (!currentlyDisabled && activeCount() <= 1) {
            root.lastError = "Oxirgi faol monitorni o‘chirib bo‘lmaydi";
            return;
        }
        if (currentlyDisabled) {
            root.runRules([name + ",preferred,auto," + sc]);
        } else {
            root.runRules([name + ",disable"]);
        }
    }

    function setScale(name, scaleVal) {
        const sc = Number(scaleVal);
        if (!isFinite(sc) || sc < 0.75 || sc > 3.0) return;
        root.runRules([name + ",preferred,auto," + sc]);
    }

    Process {
        id: probe
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text || "[]");
                    root.monitors = Array.isArray(data) ? data : [];
                } catch (e) {
                    root.lastError = "Monitor ma’lumotini o‘qib bo‘lmadi";
                }
            }
        }
    }

    Process {
        id: applyProc
        onExited: exitCode => {
            root.busy = false;
            if (exitCode !== 0)
                root.lastError = "Monitor sozlamasini qo‘llab bo‘lmadi";
            refreshDelay.restart();
        }
    }

    Timer {
        id: refreshDelay
        interval: 450
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()
}
