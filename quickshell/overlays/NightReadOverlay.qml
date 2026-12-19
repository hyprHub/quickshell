import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-night-read"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            color: "transparent"
            mask: Region {}
            visible: NightRead.overlayOpacity > 0.001

            Rectangle {
                anchors.fill: parent
                color: "#ff9b45"
                opacity: NightRead.overlayOpacity
                Behavior on opacity {
                    enabled: !Motion.reducedMotion
                    NumberAnimation { duration: Motion.base }
                }
            }
        }
    }
}
