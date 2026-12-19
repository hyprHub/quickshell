import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-eyecare"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: EyeCare.inBreak ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            color: "transparent"
            visible: EyeCare.inBreak || fade.running

            NumberAnimation {
                id: fade
                target: rootItem
                property: "opacity"
                duration: Motion.base
                easing.type: Easing.OutCubic
            }

            Connections {
                target: EyeCare
                function onInBreakChanged() {
                    fade.to = EyeCare.inBreak ? 1 : 0;
                    fade.restart();
                }
            }

            FocusScope {
                id: rootItem
                anchors.fill: parent
                opacity: EyeCare.inBreak ? 1 : 0
                focus: EyeCare.inBreak
                Keys.onEscapePressed: EyeCare.skipBreak()

                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.86)
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(392, parent.width - 48)
                    height: body.implicitHeight + 48
                    radius: Appearance.panelRadius
                    color: Prefs.apple ? Appearance.panelFill : Colors.alpha(Colors.bgAlt, 0.96)
                    border.width: 1
                    border.color: Colors.alpha(Colors.outline, 0.28)
                    antialiasing: true

                    Column {
                        id: body
                        anchors.centerIn: parent
                        width: parent.width - 48
                        spacing: 16

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 10

                            OutlineIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "eye"
                                fallback: "󰈈"
                                tint: Colors.accent
                                width: 20
                                height: 20
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Ko‘z uchun tanaffus"
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.headingSize + 2
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: EyeCare.breakClock
                            color: Colors.fg
                            font.family: Fonts.mono
                            font.pixelSize: 44
                            font.weight: Font.Medium
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: "Uzoqroqqa qarang, ko‘zingizni yengil yumib-oching va elkangizni bo‘shashtiring."
                            color: Colors.fgDim
                            font.family: Fonts.display
                            font.pixelSize: Fonts.bodySize
                        }

                        Rectangle {
                            width: parent.width
                            height: 5
                            radius: 3
                            color: Colors.alpha(Colors.outline, 0.22)

                            Rectangle {
                                height: parent.height
                                radius: parent.radius
                                width: parent.width * EyeCare.progress
                                color: Colors.accent
                                Behavior on width {
                                    enabled: !Motion.reducedMotion
                                    NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 10

                            Rectangle {
                                width: (parent.width - 10) / 2
                                height: 38
                                radius: 12
                                color: snoozeArea.containsMouse
                                    ? Colors.alpha(Colors.surface2, 0.92)
                                    : Colors.alpha(Colors.surface2, 0.64)
                                border.width: 1
                                border.color: Colors.alpha(Colors.outline, 0.28)
                                Behavior on color {
                                    enabled: !Motion.reducedMotion
                                    ColorAnimation { duration: Motion.fast }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "+5 daqiqa"
                                    color: Colors.fg
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.bodySize
                                }

                                MouseArea {
                                    id: snoozeArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Sfx.tap(); EyeCare.snooze(5); }
                                }
                            }

                            Rectangle {
                                width: (parent.width - 10) / 2
                                height: 38
                                radius: 12
                                color: skipArea.containsMouse
                                    ? Colors.alpha(Colors.accent, 0.92)
                                    : Colors.alpha(Colors.accent, 0.78)
                                Behavior on color {
                                    enabled: !Motion.reducedMotion
                                    ColorAnimation { duration: Motion.fast }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Tugatish"
                                    color: Colors.onFill(Colors.accent)
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.bodySize
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: skipArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Sfx.tap(); EyeCare.skipBreak(); }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
