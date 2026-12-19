pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    function resolve(value) {
        const v = String(value || "").trim();
        if (!v) return "";
        if (v.startsWith("/")) return "file://" + v.split("/").map(encodeURIComponent).join("/");
        if (/^(file:|image:|qrc:|data:)/.test(v)) return v;
        // Fail with an empty value, never the pink/black missing-texture tile.
        return Quickshell.iconPath(v, true);
    }
}
