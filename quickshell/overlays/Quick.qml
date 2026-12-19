import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property var draw: null
    property var dock: null
    property var desk: null

    property bool open: false
    property real anchorY: 0.42

    property var timerLoader: null

    function timerPanel() {
        if (!root.timerLoader)
            return null;
        if (!root.timerLoader.item)
            root.timerLoader.active = true;
        return root.timerLoader.item;
    }

    readonly property var soon: Timers.soonest
    readonly property bool timerRunning: root.soon !== null && !root.soon.ringing
    readonly property real timerProgress: Timers.progress(root.soon)

    function openTimer() {
        if (Timers.anyRinging) {
            Timers.dismissAll();
            return;
        }
        const panel = root.timerPanel();
        if (panel)
            panel.open("count");
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-quick"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors {
            top: true
            bottom: true
            right: true
        }

        implicitWidth: 112
        exclusiveZone: 0
        color: "transparent"

        mask: Region {
            x: island.x
            y: island.y
            width: island.width
            height: island.height
        }

        Item {
            id: island

            readonly property real targetW: root.open ? (column.implicitWidth + 24) : 24
            readonly property real targetH: root.open ? (column.implicitHeight + 24) : 72
            readonly property real rawCenterY: root.anchorY * win.height
            readonly property real clampedY: Math.max(12, Math.min(win.height - height - 12, rawCenterY - height / 2))

            anchors.right: parent.right
            anchors.rightMargin: root.open ? 14 : 6
            y: clampedY
            width: targetW
            height: targetH

            Behavior on anchors.rightMargin {
                enabled: !Motion.reducedMotion
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }
            Behavior on width {
                enabled: !Motion.reducedMotion
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }
            Behavior on height {
                enabled: !Motion.reducedMotion
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            Rectangle {
                anchors.fill: parent
                radius: root.open ? 22 : 12
                color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b,
                               root.open ? 0.92 : 0.58)
                border.width: 1
                border.color: Colors.alpha(Colors.outline, root.open ? 0.34 : 0.20)
                antialiasing: true

                Behavior on radius {
                    enabled: !Motion.reducedMotion
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on color {
                    enabled: !Motion.reducedMotion
                    ColorAnimation { duration: 160 }
                }
                Behavior on border.color {
                    enabled: !Motion.reducedMotion
                    ColorAnimation { duration: 160 }
                }

                Sheen {
                    anchors.fill: parent
                    radius: parent.radius
                    edgeOpacity: root.open ? 0.16 : 0.08
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 4
                opacity: root.open ? 0 : 1
                visible: opacity > 0.01
                Behavior on opacity {
                    enabled: !Motion.reducedMotion
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.soon !== null
                    text: Timers.clock(Timers.left(root.soon))
                    color: Timers.anyRinging ? Colors.bad : Colors.accent
                    font.family: Fonts.mono
                    font.pixelSize: Fonts.captionSize
                    rotation: 90
                }

                Repeater {
                    model: root.soon !== null ? 0 : 3

                    Rectangle {
                        width: 4
                        height: 4
                        radius: 2
                        color: Colors.fgDim
                        opacity: 0.65
                    }
                }
            }

            Column {
                id: column

                anchors.centerIn: parent
                spacing: 8
                opacity: root.open ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity {
                    enabled: !Motion.reducedMotion
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                IconButton {
                    glyph: "󰽉"
                    tip: I18n.t("quick.draw")
                    tint: Colors.accent
                    onActivated: if (root.draw) root.draw.toggle()
                }

                Item {
                    width: 36
                    height: 36

                    Canvas {
                        id: ring
                        anchors.fill: parent
                        antialiasing: true

                        readonly property real p: root.timerProgress
                        onPChanged: ring.requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            if (ring.p <= 0)
                                return;
                            ctx.lineWidth = 2;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = Timers.anyRinging ? Colors.bad : Colors.accentAlt;
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, width / 2 - 2,
                                    -Math.PI / 2,
                                    -Math.PI / 2 + Math.PI * 2 * ring.p);
                            ctx.stroke();
                        }
                    }

                    IconButton {
                        anchors.fill: parent
                        glyph: Timers.anyRinging ? "󰂚"
                             : (root.timerRunning ? "󰔛" : "󰔟")
                        tip: Timers.anyRinging
                            ? I18n.t("timer.dismiss")
                            : (root.soon ? Timers.clock(Timers.left(root.soon))
                                         : I18n.t("timer.title"))
                        tint: Timers.anyRinging ? Colors.bad : Colors.accentAlt
                        onActivated: root.openTimer()
                    }
                }

                IconButton {
                    glyph: "󰍛"
                    tip: Sys.cpu >= 0
                        ? "cpu " + Math.round(Sys.cpu) + "%  ram " + Math.round(Sys.mem) + "%"
                        : I18n.t("quick.load")
                    tint: Sys.cpu > 85 ? Colors.bad : Colors.good
                    onActivated: Sfx.usage()

                    Component.onCompleted: Sys.acquire()
                    Component.onDestruction: Sys.release()
                }

                IconButton {
                    glyph: "󰕰"
                    tip: root.dock && root.dock.pinned ? I18n.t("quick.unpinDock") : I18n.t("quick.pinDock")
                    tint: root.dock && root.dock.pinned ? Colors.accent : Colors.fgDim
                    onActivated: if (root.dock) root.dock.toggle()
                }

                IconButton {
                    glyph: "󰕮"
                    tip: I18n.t("quick.deskEdit")
                    tint: Colors.accentAlt
                    onActivated: if (root.desk) root.desk.toggle()
                }
            }

            HoverHandler {
                id: islandHover
                onHoveredChanged: {
                    if (hovered) {
                        closeDelay.stop();
                        if (!root.open) {
                            root.open = true;
                            Sfx.open();
                        }
                    } else if (root.open) {
                        closeDelay.restart();
                    }
                }
            }

            DragHandler {
                yAxis.enabled: true
                xAxis.enabled: false
                onActiveChanged: {
                    if (active)
                        return;
                    root.anchorY = Math.max(0.08,
                        Math.min(0.92, (island.y + island.height / 2) / win.height));
                    Sfx.fill();
                }
            }

            Timer {
                id: closeDelay
                interval: 260
                onTriggered: {
                    if (!islandHover.hovered) {
                        root.open = false;
                        Sfx.panelOut();
                    }
                }
            }
        }
    }
}
