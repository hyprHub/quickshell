pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string helper: Quickshell.shellPath("scripts/lock_config.py")
    readonly property string lockBin: Quickshell.shellPath("scripts/lock.sh")

    property bool loaded: false
    property bool applying: false
    property bool dirty: false
    property string lastError: ""
    property string statusText: ""

    property bool idleEnabled: true
    property int lockMinutes: 5
    property bool dpmsEnabled: true
    property int screenOffMinutes: 6
    property bool dimEnabled: true
    property int dimLeadSec: 60
    property bool lockBeforeSleep: true
    property bool lockOnWake: true

    property string bgMode: "screenshot"
    property int blurPasses: 3
    property int blurSize: 6
    property int clockSize: 86
    property bool showDate: true
    property bool showUser: true
    property bool showBattery: true
    property bool showLayout: true
    property bool animationsEnabled: true
    property string placeholder: I18n.t("lock.passwordPlaceholder")

    function _loadFromObject(cfg) {
        if (!cfg) return;
        if (cfg.idleEnabled !== undefined) root.idleEnabled = !!cfg.idleEnabled;
        if (cfg.lockMinutes !== undefined) root.lockMinutes = Number(cfg.lockMinutes);
        if (cfg.dpmsEnabled !== undefined) root.dpmsEnabled = !!cfg.dpmsEnabled;
        if (cfg.screenOffMinutes !== undefined) root.screenOffMinutes = Number(cfg.screenOffMinutes);
        if (cfg.dimEnabled !== undefined) root.dimEnabled = !!cfg.dimEnabled;
        if (cfg.dimLeadSec !== undefined) root.dimLeadSec = Number(cfg.dimLeadSec);
        if (cfg.lockBeforeSleep !== undefined) root.lockBeforeSleep = !!cfg.lockBeforeSleep;
        if (cfg.lockOnWake !== undefined) root.lockOnWake = !!cfg.lockOnWake;
        if (cfg.bgMode !== undefined) root.bgMode = String(cfg.bgMode);
        if (cfg.blurPasses !== undefined) root.blurPasses = Number(cfg.blurPasses);
        if (cfg.blurSize !== undefined) root.blurSize = Number(cfg.blurSize);
        if (cfg.clockSize !== undefined) root.clockSize = Number(cfg.clockSize);
        if (cfg.showDate !== undefined) root.showDate = !!cfg.showDate;
        if (cfg.showUser !== undefined) root.showUser = !!cfg.showUser;
        if (cfg.showBattery !== undefined) root.showBattery = !!cfg.showBattery;
        if (cfg.showLayout !== undefined) root.showLayout = !!cfg.showLayout;
        if (cfg.animationsEnabled !== undefined) root.animationsEnabled = !!cfg.animationsEnabled;
        if (cfg.placeholder !== undefined) root.placeholder = String(cfg.placeholder);
    }

    function _snapshot() {
        return {
            idleEnabled: root.idleEnabled,
            lockMinutes: root.lockMinutes,
            dpmsEnabled: root.dpmsEnabled,
            screenOffMinutes: root.screenOffMinutes,
            dimEnabled: root.dimEnabled,
            dimLeadSec: root.dimLeadSec,
            lockBeforeSleep: root.lockBeforeSleep,
            lockOnWake: root.lockOnWake,
            bgMode: root.bgMode,
            blurPasses: root.blurPasses,
            blurSize: root.blurSize,
            clockSize: root.clockSize,
            showDate: root.showDate,
            showUser: root.showUser,
            showBattery: root.showBattery,
            showLayout: root.showLayout,
            animationsEnabled: root.animationsEnabled,
            placeholder: root.placeholder
        };
    }

    function _markDirty() {
        root.dirty = true;
        root.lastError = "";
        root.statusText = "O‘zgarishlar saqlanmagan";
    }

    function setIdleEnabled(v) { root.idleEnabled = !!v; root._markDirty(); }
    function setLockMinutes(m) {
        const val = Math.max(1, Math.min(120, Math.round(m)));
        root.lockMinutes = val;
        if (root.screenOffMinutes < val) root.screenOffMinutes = val;
        const lockSec = val * 60;
        if (root.dimLeadSec >= lockSec) root.dimLeadSec = Math.max(10, lockSec - 15);
        root._markDirty();
    }
    function setDpmsEnabled(v) { root.dpmsEnabled = !!v; root._markDirty(); }
    function setScreenOffMinutes(m) {
        root.screenOffMinutes = Math.max(root.lockMinutes, Math.min(180, Math.round(m)));
        root._markDirty();
    }
    function setDimEnabled(v) { root.dimEnabled = !!v; root._markDirty(); }
    function setDimLeadSec(s) {
        const maxLead = Math.max(10, root.lockMinutes * 60 - 15);
        root.dimLeadSec = Math.max(10, Math.min(maxLead, Math.round(s)));
        root._markDirty();
    }
    function setLockBeforeSleep(v) { root.lockBeforeSleep = !!v; root._markDirty(); }
    function setLockOnWake(v) { root.lockOnWake = !!v; root._markDirty(); }
    function setBgMode(mode) { root.bgMode = String(mode); root._markDirty(); }
    function setBlurPasses(v) { root.blurPasses = Math.max(0, Math.min(5, Math.round(v))); root._markDirty(); }
    function setBlurSize(v) { root.blurSize = Math.max(2, Math.min(12, Math.round(v))); root._markDirty(); }
    function setClockSize(v) { root.clockSize = Math.max(56, Math.min(112, Math.round(v))); root._markDirty(); }
    function setShowDate(v) { root.showDate = !!v; root._markDirty(); }
    function setShowUser(v) { root.showUser = !!v; root._markDirty(); }
    function setShowBattery(v) { root.showBattery = !!v; root._markDirty(); }
    function setShowLayout(v) { root.showLayout = !!v; root._markDirty(); }
    function setAnimationsEnabled(v) { root.animationsEnabled = !!v; root._markDirty(); }
    function setPlaceholder(text) { root.placeholder = String(text); root._markDirty(); }

    function reload() {
        if (readProc.running) return;
        readProc.running = true;
    }

    function apply() {
        if (root.applying) return;
        root.applying = true;
        root.lastError = "";
        root.statusText = "Saqlanmoqda...";
        const payload = JSON.stringify(root._snapshot());
        applyProc.payload = payload;
        applyProc.command = ["python3", root.helper, "apply-json", payload];
        applyProc.running = true;
    }

    function resetDefaults() {
        if (root.applying) return;
        root.applying = true;
        root.lastError = "";
        root.statusText = "Standartga qaytarilmoqda...";
        applyProc.command = ["python3", root.helper, "reset"];
        applyProc.running = true;
    }

    function lockNow() {
        Quickshell.execDetached(["bash", root.lockBin]);
    }

    Process {
        id: readProc
        command: ["python3", root.helper, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text);
                    if (res.ok && res.config) {
                        root._loadFromObject(res.config);
                        root.loaded = true;
                        root.dirty = false;
                        root.lastError = "";
                    }
                } catch (e) {
                    root.lastError = "Sozlamalarni o‘qishda xatolik";
                }
            }
        }
    }

    Process {
        id: applyProc
        property string payload: ""
        stdout: StdioCollector {
            id: applyOut
            onStreamFinished: {
                root.applying = false;
                try {
                    const res = JSON.parse(text);
                    if (res.ok) {
                        root._loadFromObject(res.config);
                        root.dirty = false;
                        root.lastError = "";
                        root.statusText = res.hypridleRestarted
                            ? "Saqlandi va hypridle yangilandi"
                            : "Saqlandi (hypridle restart kutilmoqda)";
                        statusClearTimer.restart();
                    } else {
                        root.lastError = res.error || "Saqlashda xatolik";
                        root.statusText = "";
                    }
                } catch (e) {
                    root.lastError = "Javobni o‘qishda xatolik";
                    root.statusText = "";
                }
            }
        }
        onExited: (code) => {
            if (root.applying && code !== 0) {
                root.applying = false;
                if (!root.lastError) root.lastError = "Qo‘llash muvaffaqiyatsiz tugadi";
                root.statusText = "";
            }
        }
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        onTriggered: {
            if (!root.dirty && !root.lastError) root.statusText = "";
        }
    }

    Component.onCompleted: root.reload()
}
