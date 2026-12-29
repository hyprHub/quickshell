import Quickshell
import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Rectangle {
    id: row

    required property var entry
    property string mono: Fonts.display
    property bool fresh: false

    signal dismissed()

    readonly property bool critical: entry.critical === true
    readonly property color edge: critical ? Colors.bad : Colors.accent

    readonly property bool hasArt: entry.image !== "" || entry.icon !== ""
    readonly property color avatar: NotifHistory.appColor(entry.app)

    property bool leaving: false

    width: parent ? parent.width : 0
    height: Math.max(58, content.implicitHeight + 24)
    radius: Shape.field

    color: hover.hovered ? Qt.rgba(Colors.bgAlt.r, Colors.bgAlt.g, Colors.bgAlt.b, 0.62)
                         : Qt.rgba(Colors.bgAlt.r, Colors.bgAlt.g, Colors.bgAlt.b, 0.34)
    Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }

    border.width: 1
    border.color: critical
        ? Qt.rgba(row.edge.r, row.edge.g, row.edge.b, 0.45)
        : Qt.rgba(row.avatar.r, row.avatar.g, row.avatar.b,
                  hover.hovered ? 0.34 : 0.18)
    Behavior on border.color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }

    HoverHandler { id: hover }

    ParallelAnimation {
        id: leave
        onFinished: row.dismissed()

        NumberAnimation {
            target: slide; property: "x"; to: 60
            duration: Motion.base
            easing.type: Easing.Bezier
            easing.bezierCurve: Motion.quick
        }
        NumberAnimation {
            target: row; property: "opacity"; to: 0
            duration: Motion.base
        }
    }

    transform: Translate { id: slide }

    function dismiss() {
        if (row.leaving)
            return;
        row.leaving = true;
        leave.start();
    }

    Item {
        id: iconBox
        anchors.left: parent.left
        anchors.leftMargin: 13
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 34

        readonly property bool usb: row.entry.app === "HyprHub USB"
        readonly property string portraitSrc: (!usb && row.entry.image !== "")
            ? IconSource.resolveHistoryImage(row.entry.image) : ""
        readonly property string iconSrc: (!usb && row.entry.icon !== "")
            ? IconSource.resolve(row.entry.icon) : ""
        readonly property string usbSrc: usb
            ? IconSource.resolve(NotifKind.usbIcon(row.entry.summary)) : ""

        readonly property bool portraitReady: !usb && portraitSrc !== "" && portraitImg.status === Image.Ready
        readonly property bool usbReady: usb && usbSrc !== "" && usbImg.status === Image.Ready
        readonly property bool iconReady: !usb && !portraitReady && iconSrc !== "" && rowIconImg.status === Image.Ready

        Rectangle {
            anchors.fill: parent
            radius: iconBox.portraitReady ? width / 2 : Shape.chip
            antialiasing: true
            color: row.critical
                ? Qt.rgba(row.edge.r, row.edge.g, row.edge.b, 0.18)
                : Qt.rgba(row.avatar.r, row.avatar.g, row.avatar.b, 0.16)
            border.width: iconBox.portraitReady ? 1 : 0
            border.color: Qt.rgba(row.avatar.r, row.avatar.g, row.avatar.b, 0.45)
        }

        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: 1
            visible: iconBox.portraitReady
            radius: width / 2
            color: "transparent"

            Image {
                id: portraitImg
                anchors.fill: parent
                source: iconBox.portraitSrc
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 68
                sourceSize.height: 68
            }
        }

        Image {
            id: usbImg
            anchors.centerIn: parent
            width: 33; height: 33
            fillMode: Image.PreserveAspectFit
            smooth: true; mipmap: true
            visible: iconBox.usbReady
            source: iconBox.usbSrc
            asynchronous: true
        }

        IconImage {
            id: rowIconImg
            anchors.centerIn: parent
            visible: iconBox.iconReady
            implicitSize: 19
            source: iconBox.iconSrc
            asynchronous: true
        }

        Text {
            anchors.centerIn: parent
            visible: !iconBox.portraitReady && !iconBox.usbReady && !iconBox.iconReady
            text: NotifHistory.appLetter(row.entry.app)
            color: row.critical ? row.edge : row.avatar
            font.family: row.mono
            font.pixelSize: Fonts.headingSize
            font.weight: Font.DemiBold
        }
    }

    Column {
        id: content
        anchors.left: iconBox.right
        anchors.leftMargin: 11
        anchors.right: parent.right
        anchors.rightMargin: 40
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Row {
            width: parent.width
            spacing: 6

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: row.fresh
                width: 5
                height: 5
                radius: 3
                color: Colors.accent
            }

            Text {
                width: parent.width - (row.fresh ? 11 : 0)
                text: row.entry.summary !== "" ? row.entry.summary : row.entry.app
                textFormat: Text.PlainText
                color: Colors.fg
                opacity: 0.95
                font.family: Fonts.display
                font.pixelSize: Fonts.bodySize
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: row.entry.body
            textFormat: Text.PlainText
            color: Colors.fgDim
            opacity: 0.62
            font.family: row.mono
            font.pixelSize: Fonts.captionSize
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            maximumLineCount: 2
        }
    }

    Text {
        id: stamp
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.top: parent.top
        anchors.topMargin: 10
        text: NotifHistory.ago(row.entry.time)
        color: Colors.fgDim
        opacity: hover.hovered ? 0 : 0.45
        font.family: row.mono
        font.pixelSize: Fonts.captionSize
        Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
    }

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24
        radius: Shape.detail + 2
        color: closeHover.hovered
            ? Qt.rgba(Colors.bad.r, Colors.bad.g, Colors.bad.b, 0.22)
            : "transparent"
        opacity: hover.hovered ? 1 : 0
        Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }
        Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }

        scale: closeTap.pressed ? 0.88 : 1
        Behavior on scale { enabled: !Motion.reducedMotion; Spring {} }

        HoverHandler { id: closeHover }
        TapHandler {
            id: closeTap
            onTapped: {
                Sfx.toggleOff();
                row.dismiss();
            }
        }

        Text {
            anchors.centerIn: parent
            text: "󰅖"
            color: closeHover.hovered ? Colors.bad : Colors.fgDim
            opacity: closeHover.hovered ? 1 : 0.6
            font.family: row.mono
            font.pixelSize: Fonts.captionSize
        }
    }
}
