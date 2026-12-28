import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root
    property bool shown: false
    property bool retiring: false
    property bool trayMenuOpen: false
    function open() { root.shown = true; root.trayMenuOpen = false; BackgroundApps.dismiss(); Privacy.refresh(); }
    function toggle() { if (root.shown) root.close(); else root.open(); }
    function close() { root.trayMenuOpen = false; menuGrabTimer.stop(); root.shown = false; }
    onShownChanged: {
        if (shown) { retire.stop(); retiring = false; }
        else { root.trayMenuOpen = false; menuGrabTimer.stop(); retiring = true; retire.restart(); }
    }
    Timer { id: retire; interval: Appearance.closeMs + 40; onTriggered: root.retiring = false }
    Timer { id: menuGrabTimer; interval: 4000; onTriggered: root.trayMenuOpen = false }
    HyprlandFocusGrab {
        active: root.shown && !root.trayMenuOpen
        windows: [win]
        onCleared: if (!root.trayMenuOpen) Focus.closeOnBlur(function() { root.close(); })
    }
    PanelWindow {
        id: win
        WlrLayershell.namespace: "qs-background-apps"
        screen: Focus.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"
        visible: root.shown || root.retiring
        focusable: root.shown
        Rectangle {
            anchors.fill: parent
            color: Prefs.apple ? Appearance.scrim : "transparent"
            opacity: root.shown ? 1 : 0
            Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.base } }
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }
        Emerge {
            id: emerge
            card: card
            win: win
            open: root.shown
            cache: false
            cornerTo: Appearance.panelRadius
            originX: win.width - 140
        }
        Rectangle {
            id: card
            width: Math.min(350, parent.width - 32)
            height: Math.min(Math.max(100, parent.height - 100), content.implicitHeight + 32)
            x: parent.width - width - 16
            y: Prefs.barAtTop ? 56 : parent.height - height - 56
            radius: Appearance.panelRadius
            color: Prefs.apple ? Appearance.panelFill : Colors.alpha(Colors.bg, 0.98)
            border.width: 1
            border.color: Prefs.apple ? Appearance.panelEdge : Colors.alpha(Colors.outline, 0.42)
            opacity: emerge.on ? emerge.cardOpacity : (root.shown ? 1 : 0)
            scale: emerge.on ? 1 : (root.shown ? 1 : 0.96)
            transform: Translate { x: emerge.dx; y: emerge.dy }
            Behavior on opacity { enabled: !Motion.reducedMotion && (!emerge.on); NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
            Behavior on scale { enabled: !Motion.reducedMotion && (!emerge.on); NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
            // Consume clicks inside the card, including gaps between app rows.
            MouseArea { anchors.fill: parent }
            focus: root.shown
            Keys.onEscapePressed: root.close()
            Flickable {
                anchors.fill: parent
                anchors.margins: 16
                contentWidth: width
                contentHeight: content.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                Column {
                    id: content
                    width: parent.width
                    spacing: 12
                    Row {
                        width: parent.width
                        spacing: 8
                        OutlineIcon { name: "activity"; width: 18; height: 18; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            width: parent.width - 28
                            text: I18n.t("privacy.title")
                            color: Colors.fg; font.family: Fonts.display
                            font.pixelSize: Fonts.bodySize; font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }
                    PrivacyList { width: parent.width }
                    Rectangle { width: parent.width; height: 1; color: Colors.alpha(Colors.outline, 0.24) }
                    Text {
                        text: I18n.t("background.title") + " — " + BackgroundApps.count
                        color: Colors.fg; font.family: Fonts.display
                        font.pixelSize: Fonts.bodySize; font.weight: Font.DemiBold
                    }
                    BackgroundAppsList {
                        width: parent.width
                        hostWindow: win
                        onActivated: root.close()
                        onMenuOpened: { root.trayMenuOpen = true; menuGrabTimer.restart(); }
                    }
                }
            }
        }
    }
}
