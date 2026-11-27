pragma Singleton
import Quickshell
import QtQuick
import "root:/services"
import "root:/design"

Singleton {
    readonly property bool apple: Prefs.apple
    readonly property color panelFill: Colors.alpha(Colors.surface1, apple ? 0.94 : 0.90)
    readonly property color panelEdge: Colors.alpha(apple ? Colors.fg : Colors.outline, apple ? 0.16 : 0.55)
    readonly property color pillFill: Colors.alpha(apple ? "#08080a" : Colors.bg, 0.96)
    readonly property color pillHover: Colors.alpha(apple ? Colors.surface2 : Colors.bgAlt, 0.97)
    readonly property color pillEdge: Colors.alpha(apple ? Colors.fg : Colors.outline, apple ? 0.17 : 0.55)
    readonly property color scrim: Qt.rgba(0, 0, 0, apple ? 0.22 : 0.45)
    readonly property int panelRadius: apple ? 28 : Shape.card
    readonly property int tileRadius: apple ? 20 : 18
    readonly property real closedScale: apple ? 0.94 : 0.985
    readonly property int openMs: apple ? 380 : 220
    readonly property int closeMs: apple ? 260 : 180
    readonly property var curve: apple ? [0.22, 1, 0.36, 1, 1, 1] : Motion.standard

    function tileFill(active, hovered, tint) {
        if (apple)
            return Colors.alpha(active ? tint : (hovered ? Colors.surface3 : Colors.surface2), active ? 0.88 : 0.94);
        return Colors.alpha(active ? Colors.step(tint, Colors.surface2, 0.72) : Colors.surface2, hovered ? 0.74 : 0.62);
    }
}
