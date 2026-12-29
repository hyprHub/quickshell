import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Scope {
    id: root

    property bool pinned: false

    readonly property bool isUz: Prefs.language === "uz"

    function toggle() {
        root.pinned = !root.pinned;
        Sfx.flip(root.pinned);
    }

    function tr(uz, en) {
        return root.isUz ? uz : en;
    }

    FileView {
        id: pinStore
        path: Quickshell.env("HOME") + "/.config/hyprhub/dock-pins.json"
        watchChanges: false
        onLoadFailed: {
            if (error === FileViewError.FileNotFound)
                pinStore.writeAdapter();
        }
        adapter: JsonAdapter {
            id: pinAdapter
            property var apps: [
                "kitty",
                "firefox",
                "org.gnome.Nautilus",
                "thunar",
                "code",
                "org.telegram.desktop"
            ]
        }
    }

    function normalizeId(id) {
        return String(id || "").trim();
    }

    function isPinnedApp(appId) {
        const key = root.normalizeId(appId).toLowerCase();
        if (!key) return false;
        const list = Array.isArray(pinAdapter.apps) ? pinAdapter.apps : [];
        return list.some(x => String(x || "").toLowerCase() === key);
    }

    function togglePin(appId) {
        const clean = root.normalizeId(appId);
        if (!clean) return;
        const key = clean.toLowerCase();
        const current = Array.isArray(pinAdapter.apps) ? pinAdapter.apps.slice() : [];
        const idx = current.findIndex(x => String(x || "").toLowerCase() === key);
        if (idx >= 0) {
            current.splice(idx, 1);
            Sfx.flip(false);
        } else {
            current.push(clean);
            Sfx.flip(true);
        }
        pinAdapter.apps = current;
        pinStore.writeAdapter();
    }

    function findEntry(appId) {
        const clean = root.normalizeId(appId);
        if (!clean || typeof DesktopEntries === "undefined" || !DesktopEntries.heuristicLookup)
            return null;
        try {
            return DesktopEntries.heuristicLookup(clean) || null;
        } catch (e) {
            return null;
        }
    }

    function prettyName(appId, entry) {
        if (entry && entry.name && String(entry.name).trim() !== "")
            return String(entry.name).trim();
        const raw = root.normalizeId(appId);
        if (!raw) return "App";
        const parts = raw.split(".");
        const tail = parts[parts.length - 1].replace(/[-_]+/g, " ").trim();
        if (!tail) return raw;
        return tail.charAt(0).toUpperCase() + tail.slice(1);
    }

    function resolveIcon(appId, entry) {
        if (entry && entry.icon) {
            const fromEntry = Quickshell.iconPath(entry.icon, true);
            if (fromEntry && fromEntry !== "") return fromEntry;
        }
        const fromId = IconSource.resolve ? IconSource.resolve(appId) : "";
        if (fromId && fromId !== "") return fromId;
        return Quickshell.iconPath(appId, "application-x-executable");
    }

    function launchEntry(entry) {
        if (entry && typeof entry.execute === "function") {
            try {
                entry.execute();
                return true;
            } catch (e) {
                return false;
            }
        }
        return false;
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-dock"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                bottom: true
                left: true
                right: true
            }

            property bool hoveredEdge: false
            property bool hoveredShelf: false
            property string menuAppId: ""
            property real menuCenterX: 0
            property var menuEntry: null
            property var menuToplevels: []
            property bool menuIsPinned: false

            readonly property bool menuOpen: win.menuAppId !== ""
            readonly property bool isFullscreen: {
                const m = Hyprland.focusedMonitor;
                const ws = m ? m.activeWorkspace : null;
                return !!(ws && ws.hasFullscreen);
            }
            readonly property bool revealed: root.pinned || win.menuOpen || win.hoveredShelf
                || (win.hoveredEdge && !win.isFullscreen)
            property bool openDelayed: false
            property bool retiring: false

            onRevealedChanged: {
                if (win.revealed) {
                    hideTimer.stop();
                    if (root.pinned || win.hoveredShelf || win.menuOpen) {
                        showTimer.stop();
                        win.openDelayed = true;
                        retire.stop();
                        win.retiring = false;
                    } else {
                        showTimer.restart();
                    }
                } else {
                    showTimer.stop();
                    hideTimer.restart();
                }
            }

            Timer {
                id: showTimer
                interval: 220
                onTriggered: {
                    if (win.revealed) {
                        win.openDelayed = true;
                        retire.stop();
                        win.retiring = false;
                    }
                }
            }

            Timer {
                id: hideTimer
                interval: 420
                onTriggered: {
                    if (!win.revealed) {
                        win.openDelayed = false;
                        win.retiring = true;
                        retire.restart();
                    }
                }
            }

            Timer {
                id: retire
                interval: Motion.slow + 40
                onTriggered: win.retiring = false
            }

            function closeMenu() {
                win.menuAppId = "";
                win.menuEntry = null;
                win.menuToplevels = [];
            }

            readonly property bool open: root.pinned || win.openDelayed
            readonly property bool visibleShelf: win.items.length > 0 && (win.open || win.retiring)

            implicitHeight: (win.open || win.retiring || win.menuOpen)
                ? (Prefs.barAtTop ? 196 : 228)
                : 3
            exclusiveZone: 0
            color: "transparent"

            mask: Region {
                id: dockMask
                x: (win.open && win.items.length > 0)
                    ? Math.max(0, Math.round(Math.min(shelf.x - 10, win.menuOpen ? contextMenu.x - 8 : shelf.x - 10)))
                    : Math.round((win.width - Math.min(win.width, 420)) / 2)
                y: (win.open && win.items.length > 0)
                    ? Math.max(0, Math.round(win.menuOpen ? contextMenu.y - 8 : shelf.y - 34))
                    : Math.max(0, win.height - 3)
                width: (win.open && win.items.length > 0)
                    ? Math.round(Math.max(shelf.width + 20, win.menuOpen ? (contextMenu.x + contextMenu.width + 8) - x : 0))
                    : Math.round(Math.min(win.width, 420))
                height: (win.open && win.items.length > 0)
                    ? Math.round(win.height - y)
                    : 3
            }

            readonly property var items: {
                const runningList = ToplevelManager.toplevels
                    ? ToplevelManager.toplevels.values : [];
                const runningMap = ({});
                const runningOrder = [];
                for (const t of runningList) {
                    if (!t || !t.appId || t.appId === "")
                        continue;
                    const key = String(t.appId).toLowerCase();
                    if (!runningMap[key]) {
                        runningMap[key] = { appId: t.appId, toplevels: [t], count: 1, active: Boolean(t.activated) };
                        runningOrder.push(key);
                    } else {
                        runningMap[key].toplevels.push(t);
                        runningMap[key].count++;
                        if (t.activated) runningMap[key].active = true;
                    }
                }

                const pinsRaw = Array.isArray(pinAdapter.apps) ? pinAdapter.apps : [];
                const used = ({});
                const pinnedOut = [];
                for (const rawId of pinsRaw) {
                    const clean = root.normalizeId(rawId);
                    if (!clean) continue;
                    const key = clean.toLowerCase();
                    if (used[key]) continue;
                    const run = runningMap[key] || null;
                    const entry = root.findEntry(clean);
                    // Only show closed pinned apps that actually exist on this system.
                    if (!run && !entry) continue;
                    used[key] = true;
                    pinnedOut.push({
                        kind: "app",
                        appId: run ? run.appId : clean,
                        entry: entry,
                        name: root.prettyName(run ? run.appId : clean, entry),
                        iconSource: root.resolveIcon(run ? run.appId : clean, entry),
                        toplevels: run ? run.toplevels : [],
                        count: run ? run.count : 0,
                        active: run ? run.active : false,
                        isPinned: true
                    });
                }

                const extraOut = [];
                for (const key of runningOrder) {
                    if (used[key]) continue;
                    const run = runningMap[key];
                    const entry = root.findEntry(run.appId);
                    extraOut.push({
                        kind: "app",
                        appId: run.appId,
                        entry: entry,
                        name: root.prettyName(run.appId, entry),
                        iconSource: root.resolveIcon(run.appId, entry),
                        toplevels: run.toplevels,
                        count: run.count,
                        active: run.active,
                        isPinned: false
                    });
                }

                const out = pinnedOut.slice();
                if (pinnedOut.length > 0 && extraOut.length > 0)
                    out.push({ kind: "separator" });
                for (const item of extraOut)
                    out.push(item);
                return out;
            }

            // Bottom-edge hot zone for macOS-style auto-show
            Item {
                id: hotEdge
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(win.width, Math.max(420, shelf.width + 60))
                height: 3

                HoverHandler {
                    onHoveredChanged: win.hoveredEdge = hovered
                }
            }

            // Click outside context menu closes menu
            MouseArea {
                anchors.fill: parent
                enabled: win.menuOpen
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: win.closeMenu()
            }

            Rectangle {
                id: shelf

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: win.open ? (Prefs.barAtTop ? 12 : 46) : -96
                width: Math.min(Math.max(84, icons.implicitWidth + 26), Math.max(84, win.width - 24))
                height: 70
                radius: Math.min(22, Shape.card)
                color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.72)
                border.width: 1
                border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.24)
                antialiasing: true
                visible: win.visibleShelf
                opacity: win.open ? 1 : 0

                Behavior on anchors.bottomMargin {
                    enabled: !Motion.reducedMotion
                    NumberAnimation {
                        duration: Motion.slow
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Motion.expo
                    }
                }
                Behavior on opacity {
                    enabled: !Motion.reducedMotion
                    NumberAnimation { duration: Motion.base }
                }

                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: Qt.rgba(0, 0, 0, 0.44)
                    shadowBlur: 0.68
                    shadowVerticalOffset: 6
                }

                Sheen {
                    anchors.fill: parent
                    radius: parent.radius
                    border: false
                    grain: false
                    strength: 0.55
                }

                Row {
                    id: icons
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: win.items

                        Item {
                            id: slot

                            required property var modelData
                            readonly property bool isSep: slot.modelData.kind === "separator"

                            readonly property real dist: {
                                if (slot.isSep || !win.hoveredShelf)
                                    return 99;
                                const centre = slot.x + slot.width / 2;
                                return Math.abs(pointer.x - centre) / 56;
                            }
                            readonly property real lift:
                                slot.isSep ? 0 : Math.max(0, 1 - slot.dist * slot.dist * 0.36)

                            property real bounceY: 0

                            width: slot.isSep ? 13 : 50
                            height: 54

                            SequentialAnimation {
                                id: launchBounce
                                running: false
                                NumberAnimation { target: slot; property: "bounceY"; to: -14; duration: 150; easing.type: Easing.OutCubic }
                                NumberAnimation { target: slot; property: "bounceY"; to: 0; duration: 220; easing.type: Easing.InQuad }
                                NumberAnimation { target: slot; property: "bounceY"; to: -7; duration: 110; easing.type: Easing.OutCubic }
                                NumberAnimation { target: slot; property: "bounceY"; to: 0; duration: 140; easing.type: Easing.InQuad }
                            }

                            // Vertical divider between pinned and extra running apps
                            Rectangle {
                                visible: slot.isSep
                                anchors.centerIn: parent
                                width: 1
                                height: 34
                                radius: 0.5
                                color: Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.18)
                            }

                            IconImage {
                                id: art
                                visible: !slot.isSep

                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 9 + slot.lift * 10 - slot.bounceY

                                implicitSize: 38
                                source: slot.isSep ? "" : slot.modelData.iconSource

                                scale: 1 + slot.lift * 0.48
                                Behavior on scale { enabled: !Motion.reducedMotion; Spring {} }
                                Behavior on anchors.bottomMargin {
                                    enabled: !Motion.reducedMotion
                                    NumberAnimation { duration: Motion.fast }
                                }
                            }

                            // macOS-style running indicator dots
                            Row {
                                visible: !slot.isSep && slot.modelData.count > 0
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 1
                                spacing: 3

                                Repeater {
                                    model: slot.isSep ? 0 : Math.min(3, slot.modelData.count)

                                    Rectangle {
                                        width: slot.modelData.active ? 6 : 4
                                        height: 4
                                        radius: 2
                                        color: slot.modelData.active ? Colors.accent : Colors.fg
                                        opacity: slot.modelData.active ? 1.0 : 0.62
                                        Behavior on width { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
                                        Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
                                    }
                                }
                            }

                            // Hover name pill
                            Rectangle {
                                id: tip
                                visible: !slot.isSep && opacity > 0.01

                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.top
                                anchors.bottomMargin: 8 + slot.lift * 8
                                width: tipText.implicitWidth + 18
                                height: 24
                                radius: 10
                                color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.88)
                                border.width: 1
                                border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.25)

                                opacity: (!win.menuOpen && slot.lift > 0.72) ? 1 : 0
                                Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }

                                Text {
                                    id: tipText
                                    anchors.centerIn: parent
                                    text: slot.isSep ? "" : slot.modelData.name
                                    textFormat: Text.PlainText
                                    color: Colors.fg
                                    font.family: Fonts.sans
                                    font.pixelSize: Fonts.captionSize
                                    font.weight: Font.Medium
                                }
                            }

                            TapHandler {
                                enabled: !slot.isSep
                                acceptedButtons: Qt.LeftButton
                                onTapped: {
                                    win.closeMenu();
                                    Sfx.tap();
                                    const list = slot.modelData.toplevels || [];
                                    if (list.length > 0) {
                                        const idx = list.findIndex(t => t && t.activated);
                                        const target = idx >= 0
                                            ? list[(idx + 1) % list.length]
                                            : list[0];
                                        if (target && typeof target.activate === "function")
                                            target.activate();
                                        return;
                                    }
                                    if (root.launchEntry(slot.modelData.entry)) {
                                        if (!Motion.reducedMotion) launchBounce.restart();
                                    }
                                }
                            }

                            TapHandler {
                                enabled: !slot.isSep
                                acceptedButtons: Qt.MiddleButton
                                onTapped: {
                                    win.closeMenu();
                                    const list = slot.modelData.toplevels || [];
                                    if (list.length > 0 && list[0] && typeof list[0].close === "function") {
                                        Sfx.tap();
                                        list[0].close();
                                    }
                                }
                            }

                            TapHandler {
                                enabled: !slot.isSep
                                acceptedButtons: Qt.RightButton
                                onTapped: {
                                    Sfx.tap();
                                    if (win.menuAppId === slot.modelData.appId) {
                                        win.closeMenu();
                                        return;
                                    }
                                    win.menuAppId = slot.modelData.appId;
                                    win.menuEntry = slot.modelData.entry;
                                    win.menuToplevels = slot.modelData.toplevels || [];
                                    win.menuIsPinned = Boolean(slot.modelData.isPinned);
                                    win.menuCenterX = shelf.x + icons.x + slot.x + slot.width / 2;
                                }
                            }
                        }
                    }
                }

                QtObject {
                    id: pointer
                    property real x: 0
                }

                MouseArea {
                    id: shelfHover
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    hoverEnabled: true
                    onEntered: win.hoveredShelf = true
                    onExited: win.hoveredShelf = false
                    onPositionChanged: (mouse) => {
                        pointer.x = mouse.x - icons.x;
                    }
                }
            }

            // Compact macOS-style right-click menu
            Rectangle {
                id: contextMenu
                visible: win.menuOpen
                width: Math.max(176, menuCol.implicitWidth + 16)
                height: menuCol.implicitHeight + 12
                x: Math.max(10, Math.min(win.width - width - 10, win.menuCenterX - width / 2))
                y: Math.max(8, shelf.y - height - 10)
                radius: 14
                color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.90)
                border.width: 1
                border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.28)
                antialiasing: true

                Column {
                    id: menuCol
                    anchors.centerIn: parent
                    spacing: 2

                    // Launch / New window
                    Rectangle {
                        visible: win.menuEntry !== null
                        width: Math.max(160, openLabel.implicitWidth + 24)
                        height: 30
                        radius: 9
                        color: openHover.hovered ? Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.12) : "transparent"
                        Text {
                            id: openLabel
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: win.menuToplevels.length > 0
                                ? root.tr("Yangi oyna ochish", "New window")
                                : root.tr("Ochish", "Open")
                            textFormat: Text.PlainText
                            color: Colors.fg
                            font.family: Fonts.sans
                            font.pixelSize: Fonts.bodySize - 1
                        }
                        HoverHandler { id: openHover }
                        TapHandler {
                            onTapped: {
                                const e = win.menuEntry;
                                win.closeMenu();
                                Sfx.tap();
                                root.launchEntry(e);
                            }
                        }
                    }

                    // Pin / Unpin
                    Rectangle {
                        width: Math.max(160, pinLabel.implicitWidth + 24)
                        height: 30
                        radius: 9
                        color: pinHover.hovered ? Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.12) : "transparent"
                        Text {
                            id: pinLabel
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: win.menuIsPinned
                                ? root.tr("Dock dan olib tashlash", "Remove from Dock")
                                : root.tr("Dock ga mahkamlash", "Keep in Dock")
                            textFormat: Text.PlainText
                            color: Colors.fg
                            font.family: Fonts.sans
                            font.pixelSize: Fonts.bodySize - 1
                        }
                        HoverHandler { id: pinHover }
                        TapHandler {
                            onTapped: {
                                const id = win.menuAppId;
                                win.closeMenu();
                                root.togglePin(id);
                            }
                        }
                    }

                    // Quit / Close window
                    Rectangle {
                        visible: win.menuToplevels.length > 0
                        width: Math.max(160, closeLabel.implicitWidth + 24)
                        height: 30
                        radius: 9
                        color: closeHover.hovered ? Qt.rgba(Colors.bad.r, Colors.bad.g, Colors.bad.b, 0.22) : "transparent"
                        Text {
                            id: closeLabel
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            text: root.tr("Oynani yopish", "Close window")
                            textFormat: Text.PlainText
                            color: Colors.bad
                            font.family: Fonts.sans
                            font.pixelSize: Fonts.bodySize - 1
                        }
                        HoverHandler { id: closeHover }
                        TapHandler {
                            onTapped: {
                                const list = win.menuToplevels.slice();
                                win.closeMenu();
                                Sfx.tap();
                                if (list[0] && typeof list[0].close === "function")
                                    list[0].close();
                            }
                        }
                    }
                }
            }
        }
    }
}
