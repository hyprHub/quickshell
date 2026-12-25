pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"
Singleton {
    id: root
    readonly property string dir: Quickshell.shellPath("assets/sounds") + "/"
    readonly property string serp: root.dir
    readonly property real tapLevel: 0.35
    readonly property real uiLevel: 0.45
    readonly property real alertLevel: 0.6
    property string player: ""
    property string lastError: ""
    property var lastPlayed: ({})
    property var handles: ({})
    property int nextHandle: 1
    property double lastUi: 0
    Process {
        running: true
        command: ["sh", "-c", "command -v pw-play || command -v paplay || true"]
        stdout: StdioCollector { onStreamFinished: { root.player = this.text.trim(); if (!root.player) root.lastError = "pw-play / paplay unavailable"; } }
    }
    Process { id: uiVoice; onExited: (code, status) => { if (code !== 0) root.lastError = "Audio playback failed"; } }
    Process { id: alertVoice; onExited: (code, status) => { if (code !== 0) root.lastError = "Audio playback failed"; } }
    function command(path, level) {
        return root.player.endsWith("paplay")
            ? [root.player, "--volume=" + Math.round(level * 65536), path]
            : [root.player, "--volume=" + level.toFixed(3), path];
    }
    function spawn(path, level, gapMs, alarm) {
        if (!Prefs.sfxEnabled || !root.player || level <= 0 || !path.startsWith(root.dir) || path.indexOf("..") >= 0) return;
        const now = Date.now();
        if (now - (root.lastPlayed[path] || 0) < (gapMs === undefined ? 100 : gapMs)) return;
        const voice = alarm ? alertVoice : uiVoice;
        if (voice.running) return; // Bounded voices; discard overlap instead of queuing processes.
        const stamps = Object.assign({}, root.lastPlayed); stamps[path] = now; root.lastPlayed = stamps;
        voice.command = root.command(path, Math.max(0, Math.min(1, level)));
        root.lastError = "";
        voice.running = true;
    }
    function play(path, level, gapMs) {
        if (!Prefs.uiSounds || Date.now() - root.lastUi < 90) return;
        root.lastUi = Date.now();
        root.spawn(path, level * Prefs.sfxVolume, Math.max(100, gapMs || 0), false);
    }
    function notificationSound(path, level, gapMs) {
        if (!Prefs.notificationSounds || Dnd.active) return;
        root.spawn(path, level * Prefs.sfxVolume, gapMs, true);
    }
    function alert(path, level) { root.spawn(path, (level === undefined ? root.alertLevel : level) * Prefs.timerVolume * Prefs.sfxVolume, 350, true); }
    function loop(path, volume) { return -1; }
    function alertLoop(path, volume) { return -1; }
    function loopAt(path, volume) { return -1; }
    function stop(id) {
        if (!root.handles[id]) return;
        const records = Object.assign({}, root.handles); delete records[id]; root.handles = records;
        if (!Object.keys(records).length) alertVoice.running = false;
    }
    Connections {
        target: Prefs
        function onSfxEnabledChanged() {
            if (!Prefs.sfxEnabled) { root.handles = ({}); uiVoice.running = false; alertVoice.running = false; }
        }
    }
    Timer {
        interval: 2400; repeat: true; running: Object.keys(root.handles).length > 0
        onTriggered: {
            const records = Object.assign({}, root.handles);
            for (const id of Object.keys(records)) {
                if (Date.now() >= records[id].until) delete records[id];
            }
            root.handles = records;
            const ids = Object.keys(records);
            if (ids.length) root.alert(records[ids[0]].path, 0.85);
        }
    }
    readonly property string isle: root.dir
    readonly property real isleLevel: 0.30

    function isleOpen(tone, quiet) {
        const f = tone === "hi" ? "connect.wav" : tone === "lo" ? "disconnect.wav" : "open.wav";
        root.play(root.isle + f, root.isleLevel * (quiet ? 0.6 : 1), 120);
    }
    function isleClose()   { root.play(root.dir + "close.wav", root.isleLevel * 0.7, 120); }
    function isleShutter() { root.play(root.dir + "tap.wav", root.isleLevel * 1.3, 150); }
    function isleOk()      { root.play(root.dir + "connect.wav", root.isleLevel, 200); }
    function isleFail()    { root.play(root.dir + "disconnect.wav", root.isleLevel, 200); }

    function tap()      { root.play(root.dir + "tap.wav",  root.tapLevel, 40); }
    function tapAlt()   { root.play(root.dir + "tap.wav", root.tapLevel, 40); }
    function icon()     { root.play(root.dir + "tap.wav",   root.tapLevel, 40); }
    function press()    { root.play(root.dir + "tap.wav",           root.tapLevel, 40); }

    function toggleOn()  { root.play(root.dir + "toggle.wav", root.uiLevel, 60); }
    function toggleOff() { root.play(root.dir + "toggle.wav", root.uiLevel, 60); }
    function flip(on)    { on ? root.toggleOn() : root.toggleOff(); }

    function tick()     { root.play(root.dir + "tick.wav", 0.22, 28); }
    function type() { } // Typing remains quiet; no sound for each keystroke.
    function fill()     { root.play(root.dir + "tap.wav", root.uiLevel, 40); }

    function open()     { root.play(root.dir + "open.wav",  root.uiLevel, 80); }
    function pick()     { root.play(root.dir + "tap.wav", root.tapLevel, 40); }

    function panelIn()  { root.play(root.dir + "open.wav",  root.uiLevel, 90); }
    function panelOut() { root.play(root.dir + "close.wav", root.uiLevel, 90); }
    function panel(on)  { on ? root.panelIn() : root.panelOut(); }
    function swoosh()   { root.play(root.dir + "open.wav",   root.uiLevel, 120); }

    function netConnect()    { root.play(root.dir + "connect.wav",    root.alertLevel, 200); }
    function netDisconnect() { root.play(root.dir + "disconnect.wav", root.alertLevel, 200); }
    function radioOn()       { root.play(root.dir + "connect.wav",   root.alertLevel, 200); }
    function radioOff()      { root.play(root.dir + "disconnect.wav",  root.alertLevel, 200); }
    function netSwitch()     { root.play(root.dir + "toggle.wav",     root.uiLevel, 120); }

    function sessionStart() { root.play(root.dir + "connect.wav", root.alertLevel, 1000); }
    function sessionExit()  { root.play(root.dir + "disconnect.wav",  root.alertLevel, 1000); }
    function wave()         { root.play(root.dir + "open.wav",  root.uiLevel, 400); }
    function usage()        { root.play(root.dir + "tap.wav", root.uiLevel, 200); }
    function tip()          { root.play(root.dir + "notify.wav", root.uiLevel, 300); }

    function usbConnected() {
        root.notificationSound(root.dir + "connect.wav", 0.58, 350);
    }
    function usbDisconnected() {
        root.notificationSound(root.dir + "disconnect.wav", 0.56, 350);
    }

    function notify() {
        root.notificationSound(root.dir + Prefs.notifySound + ".wav",
                               root.alertLevel, 350);
    }

    function message() {
        root.notificationSound(root.dir + "notify.wav", 0.52, 400);
    }
    function batteryLow() {
        root.notificationSound(root.dir + "bell.wav", 0.65, 45000);
    }
    function batteryCritical() {
        root.notificationSound(root.dir + "critical.wav", 0.85, 45000);
    }

    readonly property string alarmDir: root.dir

    readonly property var alarmNames:
        ["chime", "bell", "gong", "arp", "wood", "dawn", "none"]

    function alarmPath(name) { return root.alarmDir + name + ".wav"; }

    function timerAlarm(name) {
        if (name === "none")
            return;
        root.alert(root.alarmPath(name), 0.85);
    }

    function timerAlarmLoop(name) {
        if (name === "none" || !Prefs.sfxEnabled) return -1;
        const id = root.nextHandle++;
        const records = Object.assign({}, root.handles);
        records[id] = {path: root.alarmPath(name), until: Date.now() + Math.min(600, Prefs.timerRingSec || 120) * 1000};
        root.handles = records;
        root.timerAlarm(name);
        return id;
    }
    function timerPreview(name) { root.timerAlarm(name); }
    function timerTick() { root.play(root.dir + "tick.wav", 0.15, 800); }
    function timerHalf() { root.play(root.dir + "notify.wav", 0.25, 800); }

    function critical() { root.notificationSound(root.dir + "critical.wav", 0.5, 350); }
    function limit()    { root.play(root.dir + "tick.wav", 0.45, 220); }
}
