import Quickshell
import Quickshell.Io
import QtQuick
import "root:/design"
import "root:/services"

Column {
    id: root
    width: parent ? parent.width : 420
    spacing: 10
    property bool running: false
    property bool repairing: false
    property string repairMessage: ""
    property string error: ""
    property var report: null

    function refresh() {
        if (root.running) return;
        root.running = true;
        root.error = "";
        poll.command = ["python3", Quickshell.shellDir + "/scripts/settings_health.py"];
        poll.running = true;
    }
    function repair() {
        if (root.running || root.repairing) return;
        root.repairMessage = "";
        root.repairing = true;
        patcher.command = ["python3", Quickshell.shellDir + "/scripts/hypr_integration.py", "install"];
        patcher.running = true;
    }
    Component.onCompleted: refresh()
    Process {
        id: patcher
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) throw new Error(result.error || "Integration failed");
                    root.repairMessage = I18n.t("settings.healthRepairComplete")
                        + ": " + result.installed.length
                        + " · " + I18n.t("settings.healthConflicts")
                        + ": " + result.skipped.length;
                } catch (e) { root.repairMessage = String(e); }
            }
        }
        onExited: (code) => {
            root.repairing = false;
            if (code === 0) {
                Quickshell.execDetached(["hyprctl", "reload"]);
                refreshDelay.restart();
            } else if (root.repairMessage === "") {
                root.repairMessage = I18n.t("settings.healthRepairFailed");
            }
        }
    }
    Timer { id: refreshDelay; interval: 900; onTriggered: root.refresh() }
    Process {
        id: poll
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (!r.ok) throw new Error(r.error || "Invalid status");
                    root.report = r;
                } catch (e) {
                    root.error = String(e);
                }
            }
        }
        onExited: (code) => {
            root.running = false;
            if (code !== 0 && root.error === "")
                root.error = I18n.t("settings.healthError");
        }
    }
    Text {
        width: parent.width
        text: root.report && root.report.shortcuts && root.report.shortcuts.status === "ok"
            ? I18n.t("settings.healthInstalled") + ": "
                + root.report.shortcuts.active + "/" + root.report.shortcuts.total
            : (root.running ? "…" : I18n.t("settings.healthError"))
        wrapMode: Text.WordWrap
        color: Colors.fg
        font.family: Fonts.display; font.pixelSize: Fonts.bodySize
    }
    Text {
        width: parent.width
        visible: !!root.report && root.report.shortcuts.status !== "ok"
        text: I18n.t("settings.healthError")
        color: Colors.fgDim; wrapMode: Text.WordWrap
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    Text {
        width: parent.width
        visible: !!root.report && root.report.shortcuts.conflicts.length > 0
        text: I18n.t("settings.healthConflicts") + ":\n" +
              (root.report ? root.report.shortcuts.conflicts.join("\n") : "")
        wrapMode: Text.WordWrap
        color: Colors.bad
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    Text {
        width: parent.width
        visible: !!root.report && root.report.shortcuts.unbound.length > 0
        text: I18n.t("settings.healthUnbound") + ":\n" +
              (root.report ? root.report.shortcuts.unbound.join("\n") : "")
        color: Colors.fgDim
        wrapMode: Text.WordWrap
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    Text {
        width: parent.width
        visible: !!root.report && root.report.missing.length > 0
        text: I18n.t("settings.healthMissing") + ": " +
              (root.report ? root.report.missing.join(", ") : "")
        color: Colors.fgDim
        wrapMode: Text.WordWrap
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    Text {
        width: parent.width
        visible: !!root.report && root.report.hypridle_running
        text: I18n.t("settings.healthIdle")
        color: Colors.fgDim; wrapMode: Text.WordWrap
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    Text {
        width: parent.width
        visible: root.error !== ""
        text: root.error
        color: Colors.bad; wrapMode: Text.WordWrap
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    Text {
        width: parent.width
        visible: root.repairMessage !== ""
        text: root.repairMessage
        color: Colors.fgDim; wrapMode: Text.WordWrap
        font.family: Fonts.mono; font.pixelSize: Fonts.captionSize
    }
    SettingsAction {
        width: parent.width
        glyph: "󰌌"
        label: I18n.t("settings.healthRepair")
        detail: I18n.t("settings.healthRepairHint")
        onTriggered: root.repair()
    }
    SettingsAction {
        width: parent.width
        glyph: "󰑐"
        label: I18n.t("settings.healthCheck")
        onTriggered: root.refresh()
    }
}
