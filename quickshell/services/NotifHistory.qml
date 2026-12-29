pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import "root:/design"
import "root:/services"

Singleton {
    id: root

    readonly property int limit: 200
    property var live: null
    property bool centerOpen: false
    property int sequence: 0

    readonly property var items: {
        const raw = store.items;
        if (!raw || raw.length === undefined) return [];
        const out = [];
        for (let i = 0; i < raw.length; i++) out.push(raw[i]);
        return out;
    }
    readonly property int count: items.length
    readonly property int unseen: items.filter(e => e.read !== true).length
    readonly property int seenCount: count - unseen

    FileView {
        id: file
        path: Quickshell.statePath("notification-history.json")
        blockLoading: true
        watchChanges: false
        onLoaded: {
            const old = store.items || [];
            let migrated = false;
            const oldUnread = Math.max(0, old.length - (store.seenCount || 0));
            const normalized = [];
            for (let i = 0; i < old.length; i++) {
                const entry = Object.assign({}, old[i]);
                if (!entry.uid) {
                    entry.uid = "legacy-" + i + "-" + (entry.time || 0);
                    migrated = true;
                }
                if (entry.app === "HyprHub USB" &&
                    (entry.icon !== NotifKind.usbIcon(entry.summary) || entry.image !== "")) {
                    entry.image = "";
                    entry.icon = NotifKind.usbIcon(entry.summary);
                    migrated = true;
                }
                if (typeof entry.image === "string" && entry.image !== "") {
                    const resolvedImg = IconSource.resolveHistoryImage(entry.image);
                    if (entry.image.startsWith("image://qsimage/") || entry.image.startsWith("image://icon/") || resolvedImg === "") {
                        entry.image = "";
                        migrated = true;
                    }
                }
                if (entry.read === undefined) {
                    entry.read = i >= oldUnread;
                    migrated = true;
                }
                normalized.push(entry);
            }
            if (migrated) root.commit(normalized);
        }
        onLoadFailed: function(error) {
            // Never destroy an existing unreadable history file.
            if (error === FileViewError.FileNotFound) {
                store.items = [];
                store.seenCount = 0;
                file.writeAdapter();
            } else {
                console.warn("HyprHub: notification history could not be read");
            }
        }
        JsonAdapter {
            id: store
            property var items: []
            property int seenCount: 0
        }
    }

    function commit(next) {
        const safe = next.slice(0, root.limit);
        store.items = safe;
        store.seenCount = safe.filter(e => e.read === true).length;
        file.writeAdapter();
    }

    signal added(var entry)

    function fromNotification(n) {
        return {
            uid: "n-" + Date.now().toString(36) + "-" + (++root.sequence),
            id: String(n.id),
            app: n.appName || I18n.t("notif.system"),
            icon: NotifKind.iconFor(n),
            image: IconSource.resolveHistoryImage(n.image),
            summary: n.summary || "",
            body: String(n.body || "").replace(/<[^>]*>/g, "").trim(),
            critical: n.urgency === NotificationUrgency.Critical,
            time: Date.now(),
            read: false
        };
    }

    function add(n) {
        const entry = root.fromNotification(n);
        root.commit([entry].concat(root.items));
        root.added(entry);
    }

    // Ephemeral notices can animate in the island, without filling history.
    function showTransient(n) { root.added(root.fromNotification(n)); }

    function removeAt(index) {
        if (index < 0 || index >= root.items.length) return;
        const next = root.items.slice();
        next.splice(index, 1);
        root.commit(next);
    }
    function removeId(uid) { root.removeAt(root.items.findIndex(e => e.uid === uid)); }
    function clearApp(app) { root.commit(root.items.filter(e => e.app !== app)); }
    function clear() { root.commit([]); }
    function markSeen() {
        if (!root.unseen) return;
        root.commit(root.items.map(e => Object.assign({}, e, { read: true })));
    }

    readonly property var groups: {
        const order = [];
        const byApp = ({});
        for (let i = 0; i < items.length; i++) {
            const e = items[i];
            const key = e.app;
            if (byApp[key] === undefined) {
                byApp[key] = { app: key, icon: e.icon, entries: [], critical: false };
                order.push(key);
            }
            const copy = Object.assign({}, e);
            copy.index = i;
            byApp[key].entries.push(copy);
            if (e.critical) byApp[key].critical = true;
            if (byApp[key].icon === "" && e.icon !== "") byApp[key].icon = e.icon;
        }
        return order.map(k => byApp[k]);
    }

    function appHue(app) {
        let h = 0;
        for (let i = 0; i < app.length; i++)
            h = (h * 31 + app.charCodeAt(i)) % 3600;
        return h / 3600;
    }
    function appColor(app) {
        if (app === "HyprHub USB") return Qt.rgba(0.61, 0.72, 0.81, 1);
        return Qt.hsla(root.appHue(app), Colors.statusSat, Colors.statusLight, 1);
    }
    function appLetter(app) {
        const t = (app || "?").trim();
        return t.length > 0 ? t.charAt(0).toUpperCase() : "?";
    }
    function ago(ms) {
        const diff = Date.now() - ms;
        if (diff < 60000) return I18n.t("time.now");
        const min = Math.floor(diff / 60000);
        if (min < 60) return min + I18n.t("unit.min");
        const hours = Math.floor(min / 60);
        if (hours < 24) return hours + I18n.t("unit.hour");
        if (hours < 48) return I18n.t("time.yesterday");
        return Qt.formatDateTime(new Date(ms), "dd.MM");
    }
}
