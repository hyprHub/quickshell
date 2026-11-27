pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Singleton {
    id: root

    property bool shown: false
    property string pending: ""
    property string errorMessage: ""

    readonly property int hold: 500

    function classify(command) {
        if (!command || command.length < 2) return "";
        const exe = command[0];
        if (exe === "hyprctl" && command[1] === "dispatch") return "logout";
        if ((exe === "systemctl" || exe === "loginctl") && command[1] === "reboot") return "reboot";
        if ((exe === "systemctl" || exe === "loginctl") && command[1] === "poweroff") return "poweroff";
        return "";
    }
    function run(command) {
        if (root.shown) return;
        const action = root.classify(command);
        if (!action) return; // reject unrecognized commands; no arbitrary shell
        root.pending = action;
        root.errorMessage = "";
        root.shown = true;
    }
    function fail(reason) {
        fire.stop();
        watchdog.stop();
        root.pending = "";
        root.errorMessage = reason || "The session command failed";
        errorDismiss.restart();
    }

    Process {
        id: runner
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const response = JSON.parse(text.trim());
                    if (response.ok === false)
                        root.fail(response.error || "Power command failed");
                } catch (e) { /* exit status remains authoritative */ }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && !root.errorMessage)
                root.fail("Power command failed (exit " + code + ")");
            else if (code === 0 && root.shown && !root.errorMessage)
                watchdog.restart();
        }
    }

    Timer {
        id: fire
        interval: root.hold
        repeat: false
        onTriggered: {
            if (root.pending) {
                runner.command = ["python3", Quickshell.shellDir + "/scripts/power_action.py", root.pending];
                runner.running = true;
                root.pending = "";
                watchdog.restart();
            }
        }
    }
    Timer {
        id: watchdog
        interval: 10000
        repeat: false
        // Even if the OS ignores a successful request, never trap the UI.
        onTriggered: root.fail("Session did not close. Check system logs and permissions.")
    }
    Timer {
        id: errorDismiss
        interval: 3500
        repeat: false
        onTriggered: {
            root.errorMessage = "";
            root.shown = false;
        }
    }

    LazyLoader {
        active: root.shown

        PanelWindow {
            WlrLayershell.namespace: "qs-bye"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusiveZone: -1
            color: "transparent"

            Rectangle {
                id: veil
                anchors.fill: parent
                color: Colors.bg
                opacity: 0

                NumberAnimation {
                    target: veil
                    property: "opacity"
                    running: true
                    from: 0
                    to: 1
                    duration: Motion.duration(220)
                    easing.type: Easing.OutCubic
                }
            }

            Column {
                id: farewellText
                anchors.centerIn: parent
                spacing: 10
                opacity: 0

                NumberAnimation {
                    target: farewellText
                    property: "opacity"
                    running: true
                    from: 0
                    to: 1
                    duration: Motion.duration(260)
                    easing.type: Easing.OutCubic
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Bye"
                    color: Colors.accent
                    font.family: Fonts.display
                    font.pixelSize: 64

                    transform: Scale {
                        id: pop
                        origin.x: 0
                        origin.y: 0
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 90
                    height: 2
                    radius: 1
                    color: Qt.rgba(Colors.fgDim.r, Colors.fgDim.g, Colors.fgDim.b, 0.45)
                }
            }

            Text {
                visible: root.errorMessage !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 56
                width: Math.min(parent.width - 80, 800)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: "#ffb4b4"
                font.pixelSize: Fonts.headingSize
                text: root.errorMessage
            }

            Component.onCompleted: fire.start()
        }
    }
}
