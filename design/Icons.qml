pragma Singleton
import Quickshell
import QtQuick
import "root:/services"
import "../assets/icons/Registry.js" as Registry
import "../assets/icons/Svg.js" as Svg

Singleton {
    readonly property int small: Scaler.s(14)
    readonly property int regular: Scaler.s(18)
    readonly property int large: Scaler.s(22)
    readonly property int hero: Scaler.s(28)
    readonly property var names: Object.keys(Registry.aliases)
    function canonical(value) {
        const text = String(value || "");
        if (Registry.aliases[text]) return Registry.aliases[text];
        if (text !== "") {
            const code = text.codePointAt(0).toString(16).toUpperCase();
            if (Registry.legacy[code]) return Registry.legacy[code];
        }
        return "circle-help";
    }
    function tintedSource(value, tint) {
        const name = canonical(value);
        const svg = Svg.templates[name] || Svg.templates["circle-help"];
        const channel = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
        const ink = "#" + channel(tint.r) + channel(tint.g) + channel(tint.b);
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg.replace(/#ffffff/g, ink).replace('<svg', '<svg opacity="' + tint.a + '"'));
    }
    function source(value) {
        return Quickshell.shellPath("assets/icons/" + canonical(value) + ".svg");
    }
}
