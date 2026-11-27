import QtQuick
import "root:/design"

Item {
    id: icon
    property real level: 0
    property bool charging: false
    property bool present: true
    readonly property real fraction: Math.max(0, Math.min(1, Number.isFinite(level) ? level : 0))
    readonly property color ink: charging ? Colors.good : fraction <= 0.15 ? Colors.bad : Colors.fg
    implicitWidth: 24
    implicitHeight: 16
    Item {
        id: drawing
        visible: icon.present
        anchors.centerIn: parent
        readonly property real unit: Math.max(0, Math.min(icon.width / 24, icon.height / 16))
        width: 24 * unit
        height: 16 * unit
        Rectangle {
            x: drawing.unit
            y: 2 * drawing.unit
            width: 19 * drawing.unit
            height: 12 * drawing.unit
            radius: 3.2 * drawing.unit
            color: "transparent"
            border.width: 1.8 * drawing.unit
            border.color: icon.ink
            antialiasing: true
        }
        Rectangle {
            x: 3.8 * drawing.unit
            y: 4.7 * drawing.unit
            width: 13.4 * drawing.unit * icon.fraction
            height: 6.6 * drawing.unit
            radius: Math.min(width / 2, 1.2 * drawing.unit)
            color: icon.ink
            visible: icon.fraction > 0
            antialiasing: true
        }
        Rectangle {
            x: 21.5 * drawing.unit
            y: 6 * drawing.unit
            width: 1.8 * drawing.unit
            height: 4 * drawing.unit
            radius: width / 2
            color: icon.ink
            antialiasing: true
        }
    }
    OutlineIcon {
        anchors.centerIn: parent
        name: "plug"
        width: 18; height: 18
        tint: Colors.fg
        visible: !icon.present
    }
}
