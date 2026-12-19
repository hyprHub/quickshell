import QtQuick
import "root:/design"
import "root:/services"
Item {
    id: root
    signal activated()
    width: 25
    height: 26
    readonly property color dotColor: Privacy.active
        ? (Privacy.camera ? Colors.good : Privacy.mic ? Colors.warn : Colors.accent)
        : Privacy.uncertain && Privacy.sampledAt > 0 ? Colors.warn : Colors.fgDim
    Rectangle {
        anchors.centerIn: parent
        width: 6
        height: 6
        radius: 3
        color: root.dotColor
        antialiasing: true
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: root.activated() }
}
