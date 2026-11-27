pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Singleton {
    id: root

    readonly property bool enabled: Prefs.idleEnabled
    readonly property int lockAfter: Prefs.idleLockSec
    readonly property int screenOffAfter: Prefs.idleScreenOffSec

    readonly property int dimLead: Prefs.idleDimLeadSec
    readonly property int dimAfter:
        root.screenOffAfter > 0 && root.dimLead > 0
            ? Math.max(1, root.screenOffAfter - root.dimLead) : 0

    property bool dimming: false

    readonly property string guard:
        Quickshell.shellPath("scripts/desktop_tools.py")

    property bool screenOff: false

    function run(action) {
        Quickshell.execDetached(["python3", root.guard, "idle", action]);
    }

    function wake() {
        if (!root.screenOff)
            return;
        root.screenOff = false;
        Quickshell.execDetached(["hyprctl", "dispatch", "dpms", "on"]);
    }

    IdleMonitor {
        enabled: false // managed exclusively by hypridle
        timeout: root.lockAfter
        respectInhibitors: true

        onIsIdleChanged: {
            if (isIdle)
                root.run("lock");
        }
    }

    IdleMonitor {
        enabled: root.enabled && root.dimAfter > 0
        timeout: root.dimAfter
        respectInhibitors: true

        onIsIdleChanged: root.dimming = isIdle
    }

    IdleMonitor {
        enabled: false // managed exclusively by hypridle
        timeout: root.screenOffAfter
        respectInhibitors: true

        onIsIdleChanged: {
            if (isIdle) {
                root.screenOff = true;
                root.run("dpms-off");
            } else {
                root.wake();
            }
        }
    }
}
