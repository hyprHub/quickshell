pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property bool reducedMotion: adapter.reducedMotion
    readonly property bool backgroundNotices: adapter.backgroundNotices
    readonly property bool backgroundGrid: adapter.backgroundGrid
    readonly property bool outboundEnabled: adapter.outboundEnabled
    readonly property bool btAutoRoute: adapter.btAutoRoute
    readonly property bool uiSounds: adapter.uiSounds
    readonly property bool notificationSounds: adapter.notificationSounds
    readonly property bool sfxEnabled: adapter.sfxEnabled
    readonly property real sfxVolume: Math.max(0, Math.min(1, adapter.sfxVolume))
    readonly property string notifySound: adapter.notifySound
    readonly property string language: adapter.language === "ru" ? "uz" : adapter.language
    readonly property string fontDisplay: adapter.fontDisplay
    readonly property string design: adapter.design === undefined ? "native" : adapter.design
    readonly property bool apple: root.design === "apple"
    readonly property string weatherPlace: adapter.weatherPlace
    readonly property bool weatherEnabled:
        adapter.weatherEnabled === undefined ? true : adapter.weatherEnabled
    readonly property int weatherEveryMin:
        adapter.weatherEveryMin === undefined ? 60 : adapter.weatherEveryMin
    readonly property string barPosition: adapter.barPosition
    readonly property string osdStyle: "island" // Single OSD surface: centre Dynamic Island
    readonly property string launcherMode: adapter.launcherMode === undefined ? "auto" : adapter.launcherMode
    readonly property bool barAtTop: adapter.barPosition !== "bottom"

    readonly property real uiScale: adapter.uiScale === undefined ? 1.0 : adapter.uiScale
    readonly property var monitorScales: adapter.monitorScales
    readonly property int cornerRadius:
        adapter.cornerRadius === undefined ? 12 : adapter.cornerRadius

    readonly property bool widgetsEnabled: adapter.widgetsEnabled
    readonly property bool quickActionsEnabled: adapter.quickActionsEnabled
    readonly property bool drawEnabled: adapter.drawEnabled
    readonly property bool wellbeingEnabled: adapter.wellbeingEnabled
    readonly property bool polkitEnabled: adapter.polkitEnabled
    readonly property bool dockEnabled: adapter.dockEnabled
    readonly property bool minimalMode: adapter.minimalMode

    readonly property bool guideSeen: adapter.guideSeen
    readonly property bool greetingEnabled: adapter.greetingEnabled
    readonly property bool idleEnabled: adapter.idleEnabled
    readonly property int idleLockSec: adapter.idleLockSec
    readonly property int idleScreenOffSec: adapter.idleScreenOffSec
    readonly property int idleDimLeadSec:
        adapter.idleDimLeadSec === undefined ? 45 : adapter.idleDimLeadSec

    readonly property string timerSound: adapter.timerSound
    readonly property real timerVolume: Math.max(0, Math.min(1, adapter.timerVolume))
    readonly property bool timerLoop: adapter.timerLoop
    readonly property int timerRingSec: adapter.timerRingSec
    readonly property bool timerTicking: adapter.timerTicking
    readonly property int timerTickSec: adapter.timerTickSec
    readonly property bool timerHalfway: adapter.timerHalfway
    readonly property bool timerNotify: adapter.timerNotify
    readonly property int timerSnoozeSec: adapter.timerSnoozeSec
    readonly property string timerCommand: adapter.timerCommand

    readonly property bool loaded: view.ready

    // Validated updates: do not persist unknown keys or malformed slider values.
    function set(key, value) {
        if (adapter[key] === undefined) return false;
        const current = adapter[key];
        if (typeof current === "boolean" && typeof value !== "boolean") return false;
        if (typeof current === "number") {
            if (typeof value !== "number" || !isFinite(value)) return false;
            const ranges = {
                sfxVolume: [0,1], timerVolume: [0,1],
                weatherEveryMin: [15,180], uiScale: [0.7,2.5],
                idleLockSec: [0,86400], idleScreenOffSec: [0,86400],
                idleDimLeadSec: [0,3600], cornerRadius: [0,50],
                timerRingSec: [0,86400], timerTickSec: [0,3600],
                timerSnoozeSec: [0,86400]
            };
            if (ranges[key]) value = Math.max(ranges[key][0], Math.min(ranges[key][1], value));
            const realKeys = ["sfxVolume", "timerVolume", "uiScale"];
            if (realKeys.indexOf(key) < 0) value = Math.round(value);
        }
        if (typeof current === "string") {
            if (typeof value !== "string") return false;
            if (value.length > 256) return false;
            const allowed = { barPosition: ["top", "bottom"],
                              language: ["uz", "en"], design: ["native", "apple"],
                              osdStyle: ["island"],
                              launcherMode: ["auto", "island", "panel"] };
            if (allowed[key] && allowed[key].indexOf(value) < 0) return false;
        }
        if (adapter[key] === value) return true;
        adapter[key] = value;
        view.writeAdapter();
        if (key === "design" && (value === "native" || value === "apple")) {
            root.syncAppTheme(value);
        }
        return true;
    }

    property string pendingThemeSync: ""

    function syncAppTheme(mode) {
        if (mode !== "native" && mode !== "apple") return;
        if (themeSyncProc.running) {
            root.pendingThemeSync = mode;
            return;
        }
        root.pendingThemeSync = "";
        themeSyncProc.command = [
            "python3",
            Quickshell.shellDir + "/scripts/theme_sync.py",
            "apply",
            mode
        ];
        themeSyncProc.running = true;
    }

    Process {
        id: themeSyncProc
        onExited: function(code) {
            if (code !== 0)
                console.warn("HyprHub: theme_sync.py exited with code", code);
            if (root.pendingThemeSync !== "") {
                const next = root.pendingThemeSync;
                root.pendingThemeSync = "";
                root.syncAppTheme(next);
            }
        }
    }

    function toggle(key) {
        root.set(key, !adapter[key]);
    }

    FileView {
        id: view

        property bool ready: false

        path: Quickshell.statePath("config.json")
        watchChanges: true
        onFileChanged: view.reload()
        onLoaded: {
            if (adapter.fontDisplay !== "HyprHub Sans" && adapter.fontDisplay !== "HyprHub Mono") {
                adapter.fontDisplay = "HyprHub Sans";
                view.writeAdapter();
            }
            if (adapter.language === "ru") {
                adapter.language = "uz";
                view.writeAdapter();
            }
            view.ready = true;
        }
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound) {
                view.writeAdapter();
                view.ready = true;
            }
        }

        JsonAdapter {
            id: adapter

            property bool reducedMotion: false
            property bool backgroundNotices: true
            property bool backgroundGrid: true
            property bool outboundEnabled: false
            property bool btAutoRoute: true
            property bool uiSounds: true
            property bool notificationSounds: true
            property bool sfxEnabled: true
            property real sfxVolume: 0.55
            property string notifySound: "Sine"
            property string language: "uz"
            property string fontDisplay: "HyprHub Sans"
            property string design: "native"
            property string weatherPlace: "Tashkent"
            property bool weatherEnabled: true
            property int weatherEveryMin: 60
            property string barPosition: "top"
            property string osdStyle: "island"
            property string launcherMode: "auto"

            property real uiScale: 1.0
            property var monitorScales: ({})

            property int cornerRadius: 16

            property bool widgetsEnabled: true
            property bool quickActionsEnabled: true
            property bool drawEnabled: true
            property bool wellbeingEnabled: true
            property bool polkitEnabled: false
            property bool dockEnabled: false

            property bool minimalMode: false

            property bool guideSeen: false
            property bool greetingEnabled: true

            property bool idleEnabled: true
            property int idleLockSec: 300
            property int idleScreenOffSec: 360
            property int idleDimLeadSec: 60

            property string timerSound: "chime"
            property real timerVolume: 0.8
            property bool timerLoop: true
            property int timerRingSec: 120
            property bool timerTicking: true
            property int timerTickSec: 5
            property bool timerHalfway: false
            property bool timerNotify: true
            property int timerSnoozeSec: 300
            property string timerCommand: ""
        }
    }
}
