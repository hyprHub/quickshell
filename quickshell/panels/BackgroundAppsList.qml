import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Controls as Controls
import "root:/design"
import "root:/reusables"
import "root:/services"

Column {
    id: root
    property var hostWindow: null
    property bool compact: Prefs.backgroundGrid
    property var expandedItem: null
    property var activeSubMenu: null
    signal activated()
    signal menuOpened()
    spacing: 9

    function toggleMenu(item) {
        if (!item) return;
        if (root.expandedItem === item) {
            root.expandedItem = null;
            root.activeSubMenu = null;
        } else {
            root.expandedItem = item;
            root.activeSubMenu = null;
        }
    }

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
            delegate: Column {
                id: wrapper
                required property var modelData
                readonly property bool menuExpanded: root.expandedItem === modelData && !!modelData && modelData.hasMenu
                width: (root.compact && !menuExpanded) ? Math.max(0, (root.width - 24) / 4) : root.width
                spacing: 4

                Rectangle {
                    id: entry
                    width: wrapper.width
                    height: (root.compact && !wrapper.menuExpanded) ? 80 : 56
                    radius: Prefs.apple ? 16 : 14
                    color: Prefs.apple
                        ? Appearance.tileFill(wrapper.menuExpanded, opener.containsMouse || menuArea.containsMouse, Colors.accent)
                        : Colors.alpha(Colors.surface2, (wrapper.menuExpanded || opener.containsMouse || menuArea.containsMouse) ? 0.92 : 0.64)
                    border.width: 1
                    border.color: Colors.alpha(wrapper.menuExpanded ? Colors.accent : Colors.outline, wrapper.menuExpanded ? 0.55 : 0.27)
                    scale: opener.pressed ? 0.97 : 1
                    Behavior on scale { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }

                    Image {
                        id: appIcon
                        x: (root.compact && !wrapper.menuExpanded) ? (parent.width - width) / 2 : 12
                        y: (root.compact && !wrapper.menuExpanded) ? 12 : (parent.height - height) / 2
                        width: (root.compact && !wrapper.menuExpanded) ? 30 : 26; height: width
                        source: wrapper.modelData ? wrapper.modelData.icon : ""
                        fillMode: Image.PreserveAspectFit; smooth: true
                    }
                    OutlineIcon {
                        x: appIcon.x; y: appIcon.y
                        width: appIcon.width; height: width; name: "background"
                        visible: appIcon.status !== Image.Ready
                    }
                    Column {
                        x: (root.compact && !wrapper.menuExpanded) ? 5 : 49
                        y: (root.compact && !wrapper.menuExpanded) ? 51 : 13
                        width: (root.compact && !wrapper.menuExpanded) ? parent.width - 10 : Math.max(40, parent.width - 96)
                        spacing: 4
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            horizontalAlignment: (root.compact && !wrapper.menuExpanded) ? Text.AlignHCenter : Text.AlignLeft
                            text: BackgroundApps.label(wrapper.modelData); textFormat: Text.PlainText
                            color: Colors.fg; font.family: Fonts.display
                            font.pixelSize: (root.compact && !wrapper.menuExpanded) ? 10 : 12; font.weight: Font.DemiBold
                        }
                        Text {
                            visible: !(root.compact && !wrapper.menuExpanded)
                            text: wrapper.modelData && wrapper.modelData.onlyMenu ? I18n.t("background.menu") : I18n.t("background.open")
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
                            if (!wrapper.modelData) return;
                            if (mouse.button === Qt.RightButton || wrapper.modelData.onlyMenu) {
                                Sfx.tap();
                                root.toggleMenu(wrapper.modelData);
                            } else if (mouse.button === Qt.MiddleButton) {
                                if (typeof wrapper.modelData.secondaryActivate === "function")
                                    wrapper.modelData.secondaryActivate();
                            } else {
                                wrapper.modelData.activate();
                                root.activated();
                            }
                        }
                    }
                    Controls.ToolTip {
                        visible: opener.containsMouse && !menuArea.containsMouse
                        delay: 500
                        text: BackgroundApps.label(wrapper.modelData)
                        contentItem: Text {
                            text: parent.text
                            color: Colors.fg
                            font.family: Fonts.display
                            font.pixelSize: Fonts.captionSize
                        }
                        background: Rectangle {
                            radius: Shape.detail
                            color: Colors.bg
                            border.width: 1
                            border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.35)
                        }
                    }

                    // App's own native tray menu toggle button (⋮)
                    Rectangle {
                        id: menuBtn
                        z: 5
                        anchors.right: parent.right
                        anchors.rightMargin: (root.compact && !wrapper.menuExpanded) ? 4 : 10
                        anchors.verticalCenter: (root.compact && !wrapper.menuExpanded) ? undefined : parent.verticalCenter
                        y: (root.compact && !wrapper.menuExpanded) ? 4 : 0
                        width: (root.compact && !wrapper.menuExpanded) ? 24 : 32
                        height: (root.compact && !wrapper.menuExpanded) ? 24 : 32
                        radius: 8
                        visible: !!wrapper.modelData && wrapper.modelData.hasMenu
                        color: (wrapper.menuExpanded || menuArea.containsMouse)
                            ? Colors.alpha(Colors.accent, wrapper.menuExpanded ? 0.28 : 0.18)
                            : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: wrapper.menuExpanded ? "▴" : "⋮"
                            color: (wrapper.menuExpanded || menuArea.containsMouse) ? Colors.fg : Colors.fgDim
                            font.family: Fonts.display
                            font.pixelSize: (root.compact && !wrapper.menuExpanded) ? 14 : 18
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            id: menuArea
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            enabled: !!wrapper.modelData && wrapper.modelData.hasMenu
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                Sfx.tap();
                                root.toggleMenu(wrapper.modelData);
                            }
                        }
                        Controls.ToolTip {
                            visible: menuArea.containsMouse
                            delay: 300
                            text: I18n.t("background.menu")
                            contentItem: Text {
                                text: parent.text
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.captionSize
                            }
                            background: Rectangle {
                                radius: Shape.detail
                                color: Colors.bg
                                border.width: 1
                                border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.35)
                            }
                        }
                    }
                }

                // Inline rendering of the app's own StatusNotifierItem DBus menu via QsMenuOpener.
                // Avoids Wayland popup conflicts with HyprlandFocusGrab and uses each app's real Quit/Exit entry.
                Rectangle {
                    id: menuBox
                    visible: wrapper.menuExpanded
                    width: wrapper.width
                    height: menuColumn.implicitHeight + 12
                    radius: 12
                    color: Colors.alpha(Colors.bgAlt, 0.92)
                    border.width: 1
                    border.color: Colors.alpha(Colors.outline, 0.28)

                    QsMenuOpener {
                        id: menuOpener
                        menu: wrapper.menuExpanded
                            ? (root.activeSubMenu ? root.activeSubMenu : wrapper.modelData.menu)
                            : null
                    }

                    Column {
                        id: menuColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        spacing: 2

                        Rectangle {
                            visible: root.activeSubMenu !== null
                            width: parent.width
                            height: 30
                            radius: 8
                            color: backArea.containsMouse ? Colors.alpha(Colors.accent, 0.18) : "transparent"
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                text: "← " + I18n.t("guide.back")
                                color: Colors.accent
                                font.family: Fonts.display
                                font.pixelSize: Fonts.captionSize
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: backArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { Sfx.tap(); root.activeSubMenu = null; }
                            }
                        }

                        Text {
                            visible: menuOpener.children.values.length === 0
                            width: parent.width
                            padding: 8
                            text: I18n.t("state.reading")
                            color: Colors.fgDim
                            font.family: Fonts.display
                            font.pixelSize: Fonts.captionSize
                        }

                        Repeater {
                            model: menuOpener.children.values
                            delegate: Item {
                                required property var modelData
                                width: menuColumn.width
                                height: modelData.isSeparator ? 9 : 32

                                Rectangle {
                                    visible: modelData.isSeparator
                                    anchors.centerIn: parent
                                    width: parent.width - 16
                                    height: 1
                                    color: Colors.alpha(Colors.outline, 0.24)
                                }

                                Rectangle {
                                    visible: !modelData.isSeparator
                                    anchors.fill: parent
                                    radius: 8
                                    color: itemArea.containsMouse && modelData.enabled
                                        ? Colors.alpha(Colors.accent, 0.20)
                                        : "transparent"
                                    opacity: modelData.enabled ? 1 : 0.45

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 10
                                        anchors.right: parent.right
                                        anchors.rightMargin: modelData.hasChildren ? 24 : 10
                                        elide: Text.ElideRight
                                        text: String(modelData.text || "").replace(/&/g, "")
                                        textFormat: Text.PlainText
                                        color: Colors.fg
                                        font.family: Fonts.display
                                        font.pixelSize: Fonts.captionSize
                                    }

                                    Text {
                                        visible: modelData.hasChildren
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.right: parent.right
                                        anchors.rightMargin: 10
                                        text: "›"
                                        color: Colors.fgDim
                                        font.family: Fonts.display
                                        font.pixelSize: 15
                                    }

                                    MouseArea {
                                        id: itemArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: modelData.enabled
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Sfx.tap();
                                            if (modelData.hasChildren) {
                                                root.activeSubMenu = modelData;
                                            } else {
                                                modelData.triggered();
                                                root.expandedItem = null;
                                                root.activeSubMenu = null;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
