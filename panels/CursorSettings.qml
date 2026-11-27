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
        applyProc.command = ["/home/grid/.local/bin/set-cursor.sh", root.selected, String(root.cursorSize)];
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
                          + (result.restart_session ? " · " + I18n.t("settings.cursorRestart") : "")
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
        font.family: Fonts.display
        font.pixelSize: Fonts.captionSize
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
               ? "Hyprcursor · " + I18n.t("settings.cursorLive")
               : "XCursor · " + I18n.t("settings.cursorRestart")) : ""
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
        width: parent.width
        from: 16; to: 64; stepSize: 4
        value: root.cursorSize
        onMoved: root.cursorSize = Math.round(value / 4) * 4
        enabled: !root.busy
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
