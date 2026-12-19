import QtQuick
import "root:/design"

// Central Lucide registry; legacy names resolve without changing panel logic.
Item {
    id: root
    property string name: "settings"
    property string fallback: "•"
    property color tint: Colors.fg
    implicitWidth: Icons.regular
    implicitHeight: Icons.regular
    width: implicitWidth
    height: implicitHeight
    Image {
        id: pic
        anchors.fill: parent
        source: Icons.tintedSource(root.name, root.tint)
        sourceSize: Qt.size(Math.max(1, Math.round(width * 2)), Math.max(1, Math.round(height * 2)))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        visible: status === Image.Ready

    }
    Text {
        anchors.centerIn: parent
        visible: pic.status !== Image.Ready
        text: root.fallback
        font.family: Fonts.glyph
        font.pixelSize: Math.max(12, root.height - 2)
        color: root.tint
    }
}
