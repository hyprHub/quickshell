pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // When true (or while a screenshot selector is running), HyprlandFocusGrab
    // clears will NOT dismiss open menus/panels so users can screenshot them.
    property bool shotHold: false
    property var _pendingBlur: []

    readonly property var screen: {
        const m = Hyprland.focusedMonitor;
        if (!m)
            return null;
        for (const s of Quickshell.screens) {
            if (s.name === m.name)
                return s;
        }
        return null;
    }

    function closeOnBlur(callback) {
        if (typeof callback !== "function")
            return;
        if (root.shotHold)
            return;
        root._pendingBlur.push(callback);
        if (!shotProbe.running)
            shotProbe.running = true;
    }

    Process {
        id: shotProbe
        command: [
            "sh", "-c",
            "pgrep -x slurp >/dev/null || pgrep -x hyprshot >/dev/null || pgrep -x grimblast >/dev/null || pgrep -x satty >/dev/null || pgrep -x swappy >/dev/null || pgrep -x flameshot >/dev/null || pgrep -x ksnip >/dev/null"
        ]
        onExited: (code, status) => {
            const cbs = root._pendingBlur;
            root._pendingBlur = [];
            if (code === 0 || root.shotHold)
                return; // Screenshot tool active: keep open menus visible!
            for (const fn of cbs) {
                try { fn(); } catch (e) {}
            }
        }
    }
}
