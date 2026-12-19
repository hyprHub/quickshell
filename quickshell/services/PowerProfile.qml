pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // Do not advertise a selected mode until the system service confirms it.
    property bool available: false
    property string active: ""
    readonly property var profiles: ["power-saver", "balanced", "performance"]
    property var supported: []
    property string lastError: ""
    property bool changing: false

    function parseProfiles(output) {
        // Different PPD and compatibility implementations can reorder the list.
        // A leading '*' denotes the active profile, not part of its name.
        const found = [];
        for (const line of String(output).split(/\r?\n/)) {
            const match = line.match(/^\s*\*?\s*(power-saver|balanced|performance)\s*:/);
            if (match && found.indexOf(match[1]) < 0)
                found.push(match[1]);
        }
        return found;
    }

    Process {
        id: readProfile
        command: ["/usr/bin/powerprofilesctl", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                const mode = this.text.trim();
                if (root.profiles.indexOf(mode) >= 0) {
                    root.active = mode;
                    root.available = true;
                    if (root.lastError.indexOf("Energiya xizmati") === 0) root.lastError = "";
                } else {
                    root.available = false;
                    root.active = "";
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.available = false;
                root.active = "";
                root.lastError = "Energiya xizmati bilan aloqa yo‘q. hyprhub-power-check ni ishga tushiring.";
            }
        }
    }

    Process {
        id: listProfiles
        command: ["/usr/bin/powerprofilesctl", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                // If list output is unexpected, leave supported empty. The UI
                // permits a set attempt and reports the true command result.
                root.supported = root.parseProfiles(this.text);
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) root.supported = [];
        }
    }

    Process {
        id: applyProfile
        property string attempted: ""
        onExited: (exitCode, exitStatus) => {
            root.changing = false;
            if (exitCode === 0) {
                root.lastError = "";
            } else {
                root.lastError = "Rejimni almashtirib bo‘lmadi. Terminalda: powerprofilesctl set "
                                 + attempted;
            }
            root.refresh();
        }
    }

    function refresh() {
        if (!readProfile.running) readProfile.running = true;
        if (!listProfiles.running) listProfiles.running = true;
    }

    function setProfile(profile) {
        if (root.profiles.indexOf(profile) < 0 || applyProfile.running || root.changing)
            return;
        // Do not require a successful list parse before attempting set.
        // The backend is authoritative about which profiles it supports.
        if (!root.available) {
            root.lastError = "Energiya xizmati ulanmagan. hyprhub-power-check ni ishga tushiring.";
            root.refresh();
            return;
        }
        if (root.supported.length > 0 && root.supported.indexOf(profile) < 0) {
            root.lastError = "Bu qurilmada ushbu energiya rejimi mavjud emas.";
            return;
        }
        if (root.active === profile) return;
        root.changing = true;
        root.lastError = "";
        applyProfile.attempted = profile;
        applyProfile.command = ["/usr/bin/powerprofilesctl", "set", profile];
        applyProfile.running = true;
    }

    Component.onCompleted: root.refresh()

    // Reflect changes made by laptop hotkeys/other applications.
    Timer {
        interval: 15000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }
}
