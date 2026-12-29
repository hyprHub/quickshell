import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import "root:/design"
import "root:/services"

Column {
    id: root
    width: parent ? parent.width : 420
    spacing: 9
    property var choices: []
    property var formats: ({})
    property string selected: ""
    property int cursorSize: 24
    property bool busy: false
    property bool listBusy: false
    property string message: ""
    readonly property string script: Quickshell.shellDir + "/scripts/cursor_theme.py"

    function readThemes() {
        if (!listProc.running) {
            root.listBusy = true;
            listProc.command = ["python3", root.script, "list"];
            listProc.running = true;
        }
    }
    function apply() {
        if (!root.selected || root.busy || applyProc.running) return;
        root.busy = true;
        root.message = "";
        applyProc.command = ["python3", root.script, "apply", root.selected, String(root.cursorSize)];
        applyProc.running = true;
    }
    Component.onCompleted: root.readThemes()

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    if (!data.ok) { root.message = data.error; return; }
                    root.choices = data.themes;
                    root.formats = data.formats || ({});
                    root.selected = data.themes.indexOf(data.current) >= 0
                        ? data.current : (data.themes.length ? data.themes[0] : "");
                    root.cursorSize = data.size || 24;
                } catch (e) { root.message = "Cannot read cursor themes"; }
            }
        }
    }
    Process {
        id: applyProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    root.message = result.ok
                        ? I18n.t("settings.cursorApplied")
                          + (result.restart_session ? " — " + I18n.t("settings.cursorRestart") : "")
                        : result.error;
                } catch (e) { root.message = I18n.t("settings.cursorFailed"); }
            }
        }
        onExited: (code) => {
            root.busy = false;
            if (code !== 0 && root.message === "")
                root.message = I18n.t("settings.cursorFailed");
        }
    }
    Text {
        width: parent.width
        text: I18n.t("settings.cursorTheme")
        color: Colors.fg; font.family: Fonts.display; font.pixelSize: Fonts.bodySize
    }
    ComboBox {
        id: themeBox
        width: parent.width
        height: 40
        model: root.choices
        currentIndex: root.choices.indexOf(root.selected)
        onActivated: (index) => root.selected = root.choices[index]
        enabled: root.choices.length > 0 && !root.busy
        opacity: enabled ? 1.0 : 0.55
        font.family: Fonts.display
        font.pixelSize: Fonts.bodySize - 1

        contentItem: Text {
            leftPadding: 14
            rightPadding: 34
            text: themeBox.displayText !== "" ? themeBox.displayText : (root.selected || I18n.t("settings.cursorNoThemes"))
            color: Colors.fg
            font: themeBox.font
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        indicator: Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅀"
            color: (themeBox.popup.visible || themeBox.hovered) ? Colors.accent : Colors.fgDim
            font.family: Fonts.display
            font.pixelSize: Fonts.bodySize
            rotation: themeBox.popup.visible ? 180 : 0
            Behavior on rotation { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
        }

        background: Rectangle {
            implicitHeight: 40
            radius: Shape.field
            color: themeBox.popup.visible || themeBox.hovered
                ? Qt.rgba(Colors.bgAlt.r, Colors.bgAlt.g, Colors.bgAlt.b, 0.92)
                : Qt.rgba(Colors.bgAlt.r, Colors.bgAlt.g, Colors.bgAlt.b, 0.68)
            border.width: 1
            border.color: (themeBox.popup.visible || themeBox.activeFocus)
                ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.72)
                : Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.32)
            Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }
            Behavior on border.color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }
        }

        delegate: ItemDelegate {
            id: comboItem
            width: themeBox.width
            height: 36
            highlighted: themeBox.highlightedIndex === index
            contentItem: Text {
                leftPadding: 12
                rightPadding: 12
                text: modelData
                color: (comboItem.highlighted || index === themeBox.currentIndex) ? Colors.fg : Colors.fgDim
                font.family: Fonts.display
                font.pixelSize: Fonts.bodySize - 1
                font.weight: index === themeBox.currentIndex ? Font.DemiBold : Font.Normal
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            background: Rectangle {
                radius: Shape.detail
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                color: comboItem.highlighted
                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                    : (index === themeBox.currentIndex
                        ? Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.06)
                        : "transparent")
            }
        }

        popup: Popup {
            y: themeBox.height + 6
            width: themeBox.width
            implicitHeight: Math.min(240, contentItem.implicitHeight + 10)
            padding: 5

            contentItem: ListView {
                clip: true
                implicitHeight: contentHeight
                model: themeBox.popup.visible ? themeBox.delegateModel : null
                currentIndex: themeBox.highlightedIndex
                ScrollIndicator.vertical: ScrollIndicator {}
            }

            background: Rectangle {
                radius: Shape.field
                color: Colors.bg
                border.width: 1
                border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.36)
            }
        }
    }
    Text {
        width: parent.width
        text: root.choices.length ? I18n.t("settings.cursorInstalled") + ": " + root.choices.length
                                  : I18n.t("settings.cursorNoThemes")
        color: Colors.fgDim; font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    Text {
        width: parent.width
        visible: root.selected !== "" && !!root.formats[root.selected]
        text: root.formats[root.selected]
            ? (root.formats[root.selected].hyprcursor
               ? "Hyprcursor — " + I18n.t("settings.cursorLive")
               : "XCursor — " + I18n.t("settings.cursorRestart")) : ""
        color: Colors.fgDim
        wrapMode: Text.WordWrap
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    SettingsAction {
        width: parent.width
        glyph: "󰑐"
        label: I18n.t("settings.cursorRescan")
        onTriggered: root.readThemes()
    }
    Row {
        width: parent.width; spacing: 8
        Text {
            text: I18n.t("settings.cursorSize") + ": " + root.cursorSize + "px"
            color: Colors.fg; font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
            width: parent.width - 10
        }
    }
    Slider {
        id: sizeSlider
        width: parent.width
        from: 16; to: 64; stepSize: 4
        value: root.cursorSize
        onMoved: root.cursorSize = Math.round(value / 4) * 4
        enabled: !root.busy
        opacity: enabled ? 1.0 : 0.55

        background: Rectangle {
            x: sizeSlider.leftPadding
            y: sizeSlider.topPadding + sizeSlider.availableHeight / 2 - height / 2
            implicitWidth: 200
            implicitHeight: 5
            width: sizeSlider.availableWidth
            height: implicitHeight
            radius: 3
            color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.32)

            Rectangle {
                width: sizeSlider.visualPosition * parent.width
                height: parent.height
                radius: 3
                color: Colors.accent
            }
        }

        handle: Rectangle {
            x: sizeSlider.leftPadding + sizeSlider.visualPosition * (sizeSlider.availableWidth - width)
            y: sizeSlider.topPadding + sizeSlider.availableHeight / 2 - height / 2
            implicitWidth: 16
            implicitHeight: 16
            radius: 8
            color: sizeSlider.pressed ? Colors.accent : Colors.fg
            border.width: 2
            border.color: Colors.accent
            scale: sizeSlider.pressed ? 1.08 : 1.0
            Behavior on scale { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
        }
    }
    SettingsAction {
        width: parent.width
        label: I18n.t("settings.cursorApply")
        detail: root.selected
        glyph: "󰍽"
        onTriggered: root.apply()
    }
    Text {
        visible: root.message !== ""
        width: parent.width; wrapMode: Text.WordWrap
        text: root.message; color: Colors.fgDim
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
}
