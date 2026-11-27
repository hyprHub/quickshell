import QtQuick
import "root:/design"
import "root:/reusables"

Item {
    id: row

    property string title: ""
    property string hint: ""
    property bool checked: false
    property string mono: Fonts.display

    signal toggled(bool value)

    implicitHeight: 38
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        anchors.margins: -8
        radius: Shape.chip
        color: hover.hovered
            ? Qt.rgba(Colors.fgDim.r, Colors.fgDim.g, Colors.fgDim.b, 0.06)
            : "transparent"
        Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }
    }

    HoverHandler { id: hover }

    Column {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 60
        spacing: 2

        Text {
            width: parent.width
            text: row.title
            color: Colors.fg
            opacity: row.checked ? 1 : 0.55
            elide: Text.ElideRight
            font.family: Fonts.display
            font.pixelSize: Fonts.headingSize
            Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
        }

    }

    Switch {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        checked: row.checked
        interactive: false
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: row.toggled(!row.checked)
    }
}
