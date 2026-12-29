pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    function _resolveIconUrl(v) {
        // Unwrap image://icon/<name>[?fallback=...] so missing icons return ""
        // instead of Quickshell's sharp pink/black checkerboard texture.
        let raw = v.slice("image://icon/".length);
        const q = raw.indexOf("?");
        if (q >= 0) raw = raw.slice(0, q);
        try { raw = decodeURIComponent(raw); } catch (e) {}
        raw = raw.trim();
        if (!raw) return "";
        if (raw.startsWith("/")) {
            return "file://" + raw.split("/").map(encodeURIComponent).join("/");
        }
        return Quickshell.iconPath(raw, true);
    }

    function resolve(value) {
        const v = String(value || "").trim();
        if (!v) return "";
        if (v.startsWith("image://icon/")) return root._resolveIconUrl(v);
        if (v.startsWith("/")) return "file://" + v.split("/").map(encodeURIComponent).join("/");
        if (/^(file:|image:|qrc:|data:)/.test(v)) return v;
        // Fail with an empty value, never the pink/black missing-texture tile.
        return Quickshell.iconPath(v, true);
    }

    function resolveHistoryImage(value) {
        const v = String(value || "").trim();
        if (!v) return "";
        // Ephemeral session-only textures cannot survive Quickshell restarts.
        if (v.startsWith("image://qsimage/")) return "";
        return root.resolve(v);
    }
}
