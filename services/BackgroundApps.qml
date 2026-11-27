pragma Singleton

import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import "root:/services"

Singleton {
    id: root

    // A live StatusNotifier model; no process-name polling or synthetic entries.
    readonly property var items: SystemTray.items.values
    readonly property int count: items.length
    property bool initialized: false
    property var known: []
    property var queue: []
    property var noticeItem: null
    property string noticeName: ""
    readonly property bool announcing: noticeName !== ""

    function label(item) {
        return item ? String(item.title || item.tooltipTitle || item.id || I18n.t("background.unknown")) : "";
    }

    function prime() {
        root.known = root.items.slice();
        root.initialized = true;
    }

    function reconcile() {
        if (!root.initialized) return;
        const live = root.items.slice();
        const added = live.filter(item => root.known.indexOf(item) < 0);
        root.known = live;
        root.queue = root.queue.filter(item => live.indexOf(item) >= 0).concat(Prefs.backgroundNotices ? added : []);
        if (root.noticeItem && live.indexOf(root.noticeItem) < 0) {
            hold.stop();
            root.noticeItem = null;
            root.noticeName = "";
        }
        if (!root.announcing) root.next();
    }

    function next() {
        let pending = root.queue.filter(item => root.items.indexOf(item) >= 0);
        if (pending.length === 0) {
            root.queue = [];
            root.noticeItem = null;
            root.noticeName = "";
            return;
        }
        root.noticeItem = pending.shift();
        root.queue = pending;
        root.noticeName = root.label(root.noticeItem);
        hold.restart();
    }

    function dismiss() {
        hold.stop();
        root.queue = [];
        root.noticeItem = null;
        root.noticeName = "";
    }

    Connections {
        target: Prefs
        function onBackgroundNoticesChanged() { if (!Prefs.backgroundNotices) root.dismiss(); }
    }
    onItemsChanged: debounce.restart()
    // Existing tray apps on shell startup/reload establish the baseline silently.
    Timer { interval: 1500; running: true; onTriggered: root.prime() }
    Timer { id: debounce; interval: 220; onTriggered: root.reconcile() }
    Timer { id: hold; interval: 4200; onTriggered: root.next() }
}
