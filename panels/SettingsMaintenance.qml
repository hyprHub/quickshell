import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Dialogs
import "root:/design"
import "root:/services"

Column {
    id: root
    width: parent ? parent.width : 420
    spacing: 10
    property string message: ""
    property string operation: ""
    property var versions: []
    property string selectedVersion: ""
    readonly property bool busy: task.running
    function execute(command, name) {
        if (task.running) return;
        root.operation = name;
        root.message = "";
        task.command = command;
        task.running = true;
    }
    function stateAction(name, path) {
        const command = ["python3", Quickshell.shellPath("scripts/settings_backup.py"), name, Quickshell.stateDir];
        if (path) command.push(path);
        root.execute(command, name);
    }
    function refreshVersions() {
        if (list.running) return;
        list.command = ["python3", Quickshell.shellPath("scripts/rollback.py"), "list", Quickshell.shellDir];
        list.running = true;
    }
    Component.onCompleted: root.refreshVersions()
    Process {
        id: list
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    root.versions = (result.backups || []).map(v => ({value: v.path, label: v.name.replace(/^.*backup-/, "")}));
                    if (root.versions.length > 0) root.selectedVersion = root.versions[0].value;
                } catch (e) { root.message = String(e); }
            }
        }
    }
    Process {
        id: task
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) throw new Error(result.error || I18n.t("next.failed"));
                    if (root.operation === "diagnose") {
                        const issues = Object.keys(result.checks || {}).filter(k => result.checks[k].status !== "ok").length;
                        root.message = (issues > 0 ? I18n.t("next.runtimeIssues") + ": " + issues : I18n.t("next.runtimeOK")) + "\n" + (result.path || "");
                    } else root.message = I18n.t("next.done") + (result.path ? " · " + result.path : "");
                    if (root.operation === "import" || root.operation === "undo")
                        Qt.callLater(() => Quickshell.reload(false));
                } catch (e) { root.message = String(e); }
            }
        }
    }
    FileDialog {
        id: exporter
        title: I18n.t("next.export")
        fileMode: FileDialog.SaveFile
        currentFolder: "file://" + Quickshell.env("HOME")
        defaultSuffix: "json"
        nameFilters: ["HyprHub settings (*.json)"]
        onAccepted: root.stateAction("export", String(selectedFile))
    }
    FileDialog {
        id: importer
        title: I18n.t("next.import")
        fileMode: FileDialog.OpenFile
        currentFolder: "file://" + Quickshell.env("HOME")
        nameFilters: ["HyprHub settings (*.json)"]
        onAccepted: root.stateAction("import", String(selectedFile))
    }
    SettingsAction {
        width: parent.width; glyph: "󰒓"; label: I18n.t("next.diagnose")
        detail: I18n.t("next.diagnoseHint"); enabled: !root.busy
        onTriggered: root.execute(["python3", Quickshell.shellPath("scripts/runtime_probe.py"), "--config", Quickshell.shellDir, "--save"], "diagnose")
    }
    SettingsToggle {
        width: parent.width; title: I18n.t("next.reduced")
        hint: I18n.t("next.reducedHint"); checked: Prefs.reducedMotion
        onToggled: value => Prefs.set("reducedMotion", value)
    }
    SettingsToggle {
        width: parent.width; title: I18n.t("next.notices")
        hint: I18n.t("next.noticesHint"); checked: Prefs.backgroundNotices
        onToggled: value => Prefs.set("backgroundNotices", value)
    }
    SettingsChoice {
        width: parent.width; label: I18n.t("next.trayView")
        options: [{value:"grid", label:I18n.t("next.grid")}, {value:"list", label:I18n.t("next.list")}]
        current: Prefs.backgroundGrid ? "grid" : "list"
        onPicked: value => Prefs.set("backgroundGrid", value === "grid")
    }
    SettingsToggle {
        width: parent.width; title: I18n.t("next.outbound")
        hint: I18n.t("next.outboundHint"); checked: Prefs.outboundEnabled
        onToggled: value => Prefs.set("outboundEnabled", value)
    }
    SettingsAction {
        width: parent.width; glyph: "󰈇"; label: I18n.t("next.export")
        detail: I18n.t("next.backupHint"); enabled: !root.busy
        onTriggered: exporter.open()
    }
    SettingsAction {
        width: parent.width; glyph: "󰈔"; label: I18n.t("next.import")
        detail: I18n.t("next.importHint"); enabled: !root.busy
        onTriggered: importer.open()
    }
    SettingsAction {
        width: parent.width; glyph: "󰕌"; label: I18n.t("next.undo")
        enabled: !root.busy
        onTriggered: root.stateAction("undo", "")
    }
    SettingsAction {
        width: parent.width; glyph: "󰔎"; label: I18n.t("next.resetTheme")
        onTriggered: Prefs.set("design", "native")
    }
    SettingsChoice {
        width: parent.width; visible: root.versions.length > 0
        label: I18n.t("next.version"); options: root.versions; current: root.selectedVersion
        onPicked: value => root.selectedVersion = value
    }
    SettingsAction {
        width: parent.width; glyph: "󰁯"; label: I18n.t("next.rollback")
        detail: root.selectedVersion || I18n.t("next.noBackup")
        enabled: !root.busy && root.selectedVersion !== ""
        onTriggered: root.execute(["python3", Quickshell.shellPath("scripts/rollback.py"), "restore", Quickshell.shellDir, root.selectedVersion, "--restart"], "rollback")
    }
    Text {
        width: parent.width; visible: root.busy || root.message !== ""
        text: root.busy ? "…" : root.message; textFormat: Text.PlainText
        wrapMode: Text.WordWrap; color: Colors.fgDim
        font.family: Fonts.display; font.pixelSize: Fonts.captionSize
    }
}
