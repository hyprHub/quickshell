import QtQuick
import "root:/design"

Rectangle {
    id: action
    property string label: ""
    property string detail: ""
    property string glyph: "󰐊"
    signal triggered()

    width: parent ? parent.width : 400
    height: 42
    radius: Shape.chip
    color: hovered.hovered ? Colors.alpha(Colors.accent, 0.14)
                           : Colors.alpha(Colors.fgDim, 0.055)
    border.width: 1
    border.color: Colors.alpha(Colors.accent, hovered.hovered ? 0.40 : 0.18)
    Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.duration(140) } }
    HoverHandler { id: hovered }
    Row {
        anchors.left: parent.left
        anchors.leftMargin: 13
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        Text {
            text: action.glyph; color: Colors.accent
            font.family: Fonts.glyph; font.pixelSize: Fonts.titleSize
            anchors.verticalCenter: parent.verticalCenter
        }
        Column {
            width: parent.width - 55
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                text: action.label; color: Colors.fg
                width: parent.width; elide: Text.ElideRight
                font.family: Fonts.display; font.pixelSize: Fonts.bodySize
                font.weight: Font.DemiBold
            }
        }
        Text {
            text: "›"; color: Colors.fgDim
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 20
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: action.triggered()
    }
}
