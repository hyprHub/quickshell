import Quickshell
import QtQuick
import QtQuick.Controls as Controls
import "root:/design"
import "root:/reusables"
import "root:/services"

Column {
    id: root
    property var hostWindow: null
    property bool compact: Prefs.backgroundGrid
    signal activated()
    spacing: 9
    Text {
        width: parent.width
        visible: BackgroundApps.count === 0
        text: I18n.t("background.empty")
        color: Colors.fgDim; wrapMode: Text.WordWrap
        font.family: Fonts.display; font.pixelSize: Fonts.bodySize
    }
    Flow {
        width: parent.width
        spacing: 8
        Repeater {
            model: BackgroundApps.items
            delegate: Rectangle {
                id: entry
                required property var modelData
                width: root.compact ? (root.width - 24) / 4 : root.width
                height: root.compact ? 80 : 56
                radius: Prefs.apple ? 16 : 14
                color: Prefs.apple ? Appearance.tileFill(false, opener.containsMouse, Colors.accent)
                                  : Colors.alpha(Colors.surface2, opener.containsMouse ? 0.92 : 0.64)
                border.width: 1; border.color: Colors.alpha(Colors.outline, 0.27)
                scale: opener.pressed ? 0.96 : 1
                Behavior on scale { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
                function showMenu(mouse, sourceItem) {
                    if (!entry.modelData || !entry.modelData.hasMenu || !root.hostWindow) return;
                    const point = sourceItem.mapToItem(root.hostWindow.contentItem, mouse.x, mouse.y);
                    entry.modelData.display(root.hostWindow, Math.round(point.x), Math.round(point.y));
                }
                Image {
                    id: appIcon
                    x: root.compact ? (parent.width-width)/2 : 12
                    y: root.compact ? 12 : (parent.height-height)/2
                    width: root.compact ? 30 : 26; height: width
                    source: entry.modelData ? entry.modelData.icon : ""
                    fillMode: Image.PreserveAspectFit; smooth: true
                }
                OutlineIcon {
                    x: appIcon.x; y: appIcon.y
                    width: appIcon.width; height: width; name: "background"
                    visible: appIcon.status !== Image.Ready
                }
                Column {
                    x: root.compact ? 5 : 49
                    y: root.compact ? 51 : 13
                    width: root.compact ? parent.width-10 : parent.width-100
                    spacing: 4
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        horizontalAlignment: root.compact ? Text.AlignHCenter : Text.AlignLeft
                        text: BackgroundApps.label(entry.modelData); textFormat: Text.PlainText
                        color: Colors.fg; font.family: Fonts.display
                        font.pixelSize: root.compact ? 10 : 12; font.weight: Font.DemiBold
                    }
                    Text {
                        visible: !root.compact
                        text: entry.modelData && entry.modelData.onlyMenu ? I18n.t("background.menu") : I18n.t("background.open")
                        color: Colors.fgDim; font.family: Fonts.display; font.pixelSize: Fonts.captionSize
                    }
                }
                MouseArea {
                    id: opener
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (!entry.modelData) return;
                        if (mouse.button === Qt.RightButton || entry.modelData.onlyMenu) entry.showMenu(mouse, opener);
                        else if (mouse.button === Qt.MiddleButton) entry.modelData.secondaryActivate();
                        else { entry.modelData.activate(); root.activated(); }
                    }
                }
                Controls.ToolTip { visible: opener.containsMouse; delay: 500; text: BackgroundApps.label(entry.modelData) }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: root.compact ? 5 : 16
                    y: root.compact ? 0 : 13
                    text: "⋮"; color: Colors.fgDim; font.pixelSize: 22
                    visible: !!entry.modelData && entry.modelData.hasMenu
                }
                MouseArea {
                    id: menuArea
                    anchors.right: parent.right
                    width: root.compact ? 22 : 40; height: root.compact ? 28 : parent.height
                    enabled: !!entry.modelData && entry.modelData.hasMenu
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => entry.showMenu(mouse, menuArea)
                }
            }
        }
    }
}
