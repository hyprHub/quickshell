import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import Quickshell.Wayland
import "root:/design"
import "root:/services"

Scope {
    id: root

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: true
        inlineReplySupported: true

        onNotification: function (n) {
            // Keep notifications alive for the island and user interactions.
            // Every application, including transient Telegram notifications,
            // must pass through the same centre-island pipeline.
            n.tracked = true;
            if (n.lastGeneration) {
                // Quickshell keeps objects across a config reload; never add
                // duplicate history rows or play a new notification sound.
                n.expire();
                return;
            }
            const center = IslandConfig.s("enabled") && IslandConfig.on("notif");
            if (!n.transient)
                NotifHistory.add(n);
            else if (!Dnd.active)
                NotifHistory.showTransient(n);
            if (Dnd.active || NotifHistory.centerOpen) {
                n.expire();
                return;
            }
            NotifHistory.live = center ? n : null;
            if (center)
                root.eat(n);
            const app = String(n.appName || "");
            if (n.appName === "HyprHub USB") {
                if (n.summary === "USB qurilma ulandi") Sfx.usbConnected();
                else if (n.summary === "USB qurilma uzildi") Sfx.usbDisconnected();
                else Sfx.notify();
            } else if (n.urgency === NotificationUrgency.Critical) {
                Sfx.critical();
            } else if (/telegram|discord|signal|whatsapp|slack|messenger/i.test(app)) {
                Sfx.message();
            } else {
                Sfx.notify();
            }
        }
    }

    property var eaten: ({})

    function eat(n) {
        const next = Object.assign({}, root.eaten);
        next[n.id] = true;
        root.eaten = next;
        n.closed.connect(() => {
            const left = Object.assign({}, root.eaten);
            delete left[n.id];
            root.eaten = left;
        });
    }

    readonly property int popups: {
        const list = server.trackedNotifications.values;
        let k = 0;
        for (let i = 0; i < list.length; i++) {
            if (!root.eaten[list[i].id])
                k++;
        }
        return k;
    }

    PanelWindow {
        WlrLayershell.namespace: "qs-notifications"
        id: win
        screen: Focus.screen
        visible: root.popups > 0 && !NotifHistory.centerOpen

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusiveZone: 0
        color: "transparent"

        mask: Region { item: col }

        Column {
            id: col
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Prefs.barAtTop ? 42 : 12
            anchors.rightMargin: 12
            spacing: 10

            move: Transition {
                SpringAnimation {
                    properties: "y"
                    spring: Motion.panelSpring
                    damping: Motion.panelDamping
                    mass: Motion.panelMass
                    epsilon: 0.001
                }
            }

            Repeater {
                model: server.trackedNotifications

                Loader {
                    id: slot
                    required property var modelData
                    active: !root.eaten[slot.modelData.id]
                    visible: slot.active
                    sourceComponent: Component {
                        NotificationCard {
                            modelData: slot.modelData
                            onClosed: slot.modelData.dismiss()
                        }
                    }
                }
            }
        }
    }
}
