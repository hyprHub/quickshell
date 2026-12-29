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
    property string selected: ""
    property bool busy: false
    property bool listBusy: false
    property string message: ""
    readonly property string script: Quickshell.shellDir + "/scripts/icon_theme.py"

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
        applyProc.command = ["python3", root.script, "apply", root.selected];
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
                    root.choices = data.themes || [];
                    root.selected = root.choices.indexOf(data.current) >= 0
                        ? data.current : (root.choices.length ? root.choices[0] : "");
                } catch (e) {
                    root.message = Prefs.language === "uz"
                        ? "Ikon mavzularini o‘qib bo‘lmadi"
                        : "Cannot read icon themes";
                }
            }
        }
        onExited: root.listBusy = false
    }

    Process {
        id: applyProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.ok) {
                        root.message = Prefs.language === "uz"
                            ? "Ikon mavzusi qo‘llandi (" + result.theme + "). Ochiq ilovalarni qayta ishga tushiring."
                            : "Icon theme applied (" + result.theme + "). Restart open apps to see changes.";
                    } else {
                        root.message = result.error || "";
                    }
                } catch (e) {
                    root.message = Prefs.language === "uz"
                        ? "Ikon mavzusini qo‘llab bo‘lmadi"
                        : "Could not apply icon theme";
                }
            }
        }
        onExited: (code) => {
            root.busy = false;
            if (code !== 0 && root.message === "") {
                root.message = Prefs.language === "uz"
                    ? "Ikon mavzusini qo‘llab bo‘lmadi"
                    : "Could not apply icon theme";
            }
        }
    }

    Text {
        width: parent.width
        text: Prefs.language === "uz" ? "O‘rnatilgan ikon mavzusi" : "Installed icon theme"
        color: Colors.fg
        font.family: Fonts.display
        font.pixelSize: Fonts.bodySize
    }

    ComboBox {
        id: iconBox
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
            text: iconBox.displayText !== ""
                ? iconBox.displayText
                : (root.selected || (Prefs.language === "uz" ? "Ikon mavzulari topilmadi" : "No icon themes found"))
            color: Colors.fg
            font: iconBox.font
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        indicator: Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅀"
            color: (iconBox.popup.visible || iconBox.hovered) ? Colors.accent : Colors.fgDim
            font.family: Fonts.display
            font.pixelSize: Fonts.bodySize
            rotation: iconBox.popup.visible ? 180 : 0
            Behavior on rotation { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
        }

        background: Rectangle {
            implicitHeight: 40
            radius: Shape.field
            color: iconBox.popup.visible || iconBox.hovered
                ? Qt.rgba(Colors.bgAlt.r, Colors.bgAlt.g, Colors.bgAlt.b, 0.92)
                : Qt.rgba(Colors.bgAlt.r, Colors.bgAlt.g, Colors.bgAlt.b, 0.68)
            border.width: 1
            border.color: (iconBox.popup.visible || iconBox.activeFocus)
                ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.72)
                : Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.32)
            Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }
            Behavior on border.color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }
        }

        delegate: ItemDelegate {
            id: iconItem
            width: iconBox.width
            height: 36
            highlighted: iconBox.highlightedIndex === index
            contentItem: Text {
                leftPadding: 12
                rightPadding: 12
                text: modelData
                color: (iconItem.highlighted || index === iconBox.currentIndex) ? Colors.fg : Colors.fgDim
                font.family: Fonts.display
                font.pixelSize: Fonts.bodySize - 1
                font.weight: index === iconBox.currentIndex ? Font.DemiBold : Font.Normal
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            background: Rectangle {
                radius: Shape.detail
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                color: iconItem.highlighted
                    ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.18)
                    : (index === iconBox.currentIndex
                        ? Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.06)
                        : "transparent")
            }
        }

        popup: Popup {
            y: iconBox.height + 6
            width: iconBox.width
            implicitHeight: Math.min(240, contentItem.implicitHeight + 10)
            padding: 5

            contentItem: ListView {
                clip: true
                implicitHeight: contentHeight
                model: iconBox.popup.visible ? iconBox.delegateModel : null
                currentIndex: iconBox.highlightedIndex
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
        text: root.choices.length
            ? (Prefs.language === "uz" ? "Mavjud mavzular: " : "Available themes: ") + root.choices.length
            : (Prefs.language === "uz" ? "Ikon mavzulari topilmadi" : "No icon themes found")
        color: Colors.fgDim
        font.family: Fonts.mono
        font.pixelSize: Fonts.captionSize
    }

    SettingsAction {
        width: parent.width
        glyph: "󰑐"
        label: Prefs.language === "uz" ? "Ikon mavzularini qayta qidirish" : "Rescan icon themes"
        onTriggered: root.readThemes()
    }

    SettingsAction {
        width: parent.width
        glyph: "󰀻"
        label: Prefs.language === "uz" ? "Ikon mavzusini qo‘llash (GTK va Qt)" : "Apply icon theme (GTK & Qt)"
        detail: root.selected
        onTriggered: root.apply()
    }

    Text {
        visible: root.message !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.message
        color: Colors.fgDim
        font.family: Fonts.mono
        font.pixelSize: Fonts.captionSize
    }
}
