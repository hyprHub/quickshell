import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root

    property bool pinned: false

    function toggle() {
        root.pinned = !root.pinned;
        Sfx.flip(root.pinned);
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-dock"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                bottom: true
                left: true
                right: true
            }

            readonly property bool open: root.pinned
            property bool retiring: false
            onOpenChanged: {
                if (open) { retire.stop(); retiring = false; }
                else { retiring = true; retire.restart(); }
            }
            Timer {
                id: retire
                interval: Motion.slow + 40
                onTriggered: win.retiring = false
            }

            implicitHeight: (win.open || win.retiring) ? (Prefs.barAtTop ? 132 : 164) : 1
            exclusiveZone: 0
            color: "transparent"

            mask: Region {
                x: (win.open && win.apps.length > 0) ? Math.max(0, Math.round(shelf.x)) : 0
                y: (win.open && win.apps.length > 0) ? Math.max(0, Math.round(shelf.y - 24)) : 0
                width: (win.open && win.apps.length > 0) ? Math.round(shelf.width) : 0
                height: (win.open && win.apps.length > 0) ? Math.round(shelf.height + 24) : 0
            }

            readonly property var apps: {
                const list = ToplevelManager.toplevels
                    ? ToplevelManager.toplevels.values : [];
                const seen = ({});
                const out = [];
                for (const t of list) {
                    if (!t || !t.appId || t.appId === "")
                        continue;
                    if (seen[t.appId] !== undefined) {
                        out[seen[t.appId]].toplevels.push(t);
                        out[seen[t.appId]].count++;
                        continue;
                    }
                    seen[t.appId] = out.length;
                    out.push({ appId: t.appId, toplevel: t, toplevels: [t], count: 1 });
                }
                return out;
            }

            Rectangle {
                id: shelf

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: win.open ? (Prefs.barAtTop ? 12 : 46) : -96
                width: Math.min(Math.max(84, icons.implicitWidth + 28), Math.max(84, win.width - 24))
                height: 78
                radius: Shape.card
                color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.88)
                antialiasing: true
                visible: win.apps.length > 0 && (win.open || win.retiring)

                opacity: win.open ? 1 : 0

                Behavior on anchors.bottomMargin {
                    enabled: !Motion.reducedMotion
                    NumberAnimation {
                        duration: Motion.slow
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Motion.expo
                    }
                }
                Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.base } }

                Sheen {
                    anchors.fill: parent
                    radius: parent.radius
                    edgeOpacity: 0.18
                }

                Row {
                    id: icons
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: win.apps

                        Item {
                            id: slot

                            required property var modelData

                            readonly property real dist: {
                                if (!shelfHover.containsMouse)
                                    return 99;
                                const centre = slot.x + slot.width / 2;
                                return Math.abs(pointer.x - centre) / 58;
                            }
                            readonly property real lift:
                                Math.max(0, 1 - slot.dist * slot.dist * 0.35)

                            width: 52
                            height: 58

                            IconImage {
                                id: art

                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 10 + slot.lift * 10

                                implicitSize: 38
                                source: Quickshell.iconPath(slot.modelData.appId,
                                                            "application-x-executable")

                                scale: 1 + slot.lift * 0.55
                                Behavior on scale { enabled: !Motion.reducedMotion; Spring {} }
                                Behavior on anchors.bottomMargin {
                                    enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast }
                                }
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                spacing: 3

                                Repeater {
                                    model: Math.min(3, slot.modelData.count)

                                    Rectangle {
                                        width: 3
                                        height: 3
                                        radius: 1.5
                                        color: Colors.accent
                                        opacity: 0.7
                                    }
                                }
                            }

                            Rectangle {
                                id: tip

                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.top
                                anchors.bottomMargin: 4
                                width: tipText.implicitWidth + 16
                                height: 22
                                radius: 8
                                color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.96)
                                border.width: 1
                                border.color: Qt.rgba(Colors.outline.r, Colors.outline.g,
                                                      Colors.outline.b, 0.2)

                                opacity: slot.lift > 0.75 ? 1 : 0
                                visible: opacity > 0.01
                                Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }

                                Text {
                                    id: tipText
                                    anchors.centerIn: parent
                                    text: slot.modelData.appId
                                    textFormat: Text.PlainText
                                    color: Colors.fgDim
                                    font.family: Fonts.mono
                                    font.pixelSize: Fonts.captionSize
                                }
                            }

                            TapHandler {
                                onTapped: {
                                    Sfx.tap();
                                    const list = slot.modelData.toplevels || [];
                                    if (list.length === 0) return;
                                    let idx = list.findIndex(t => t && t.activated);
                                    const target = idx >= 0
                                        ? list[(idx + 1) % list.length]
                                        : list[0];
                                    if (target && typeof target.activate === "function")
                                        target.activate();
                                }
                            }
                        }
                    }
                }

                QtObject {
                    id: pointer
                    property real x: 0
                }

                MouseArea {
                    id: shelfHover
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    hoverEnabled: true
                    onPositionChanged: (mouse) => {
                        pointer.x = mouse.x - icons.x;
                    }
                }
            }
        }
    }
}
