import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property bool retiring: false
    Timer { id: retire; interval: Appearance.closeMs + 40; onTriggered: root.retiring = false }
    property string side: "right"
    property bool backgroundExpanded: false
    property bool monitorsExpanded: false
    property bool trayMenuOpen: false
    Timer { id: menuGrabTimer; interval: 4000; onTriggered: root.trayMenuOpen = false }

    function showBackground() {
        root.side = "right";
        root.backgroundExpanded = true;
        root.shown = true;
        BackgroundApps.dismiss();
        Qt.callLater(() => { scroller.contentY = 0; });
    }
    signal panelRequested(string name, string tab)

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)

    readonly property string sinkLabel: {
        if (!root.sink)
            return I18n.t("hub.audioNotFound");
        let value = root.sink.description || root.sink.nickname
                    || root.sink.name || I18n.t("hub.audioOutput");
        value = String(value).replace(/\s*\(.*\)\s*$/, "");
        const cut = value.indexOf(" - ");
        if (cut > 3)
            value = value.substring(0, cut);
        return value;
    }

    function toggle(which) {
        if (root.shown && root.side === which) {
            root.close();
            return;
        }
        root.side = which === "left" ? "left" : "right";
        root.shown = true;
    }

    function close() { root.trayMenuOpen = false; menuGrabTimer.stop(); root.shown = false; }

    function open(name, tab) {
        root.close();
        root.panelRequested(name, tab || "");
    }

    onShownChanged: {
        if (root.shown) Sys.acquire(); else Sys.release();
        if (root.shown) { retire.stop(); root.retiring = false; }
        else { root.retiring = true; retire.restart(); }
        if (root.shown) {
            Network.refresh();
            Bt.refresh();
            PowerProfile.refresh();
            Displays.refresh();
        }
    }



    Component.onDestruction: if (root.shown) Sys.release()

    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    component ActionTile: Rectangle {
        id: tile
        property string glyph: ""
        property string iconName: "settings"
        property string title: ""
        property string detail: ""
        property color tint: Colors.accent
        property bool active: false
        signal activated()

        readonly property bool compact: height <= 58
        readonly property bool filled: Prefs.apple && active
        readonly property color foreground: filled ? Colors.onFill(tile.color) : Colors.fg
        height: detail === "" ? 56 : 64
        radius: Appearance.tileRadius
        color: Appearance.tileFill(active, mouse.containsMouse, tint)
        border.width: 1
        border.color: Colors.alpha(active ? tint : Colors.outline,
                                   mouse.containsMouse ? 0.43 : 0.29)
        scale: mouse.pressed ? (Prefs.apple ? 0.96 : 0.985) : 1.0
        Behavior on scale { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
        antialiasing: true
        Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }
        Behavior on border.color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }

        OutlineIcon {
            anchors.left: parent.left
            anchors.leftMargin: tile.compact ? 11 : 16
            anchors.verticalCenter: parent.verticalCenter
            name: tile.iconName
            fallback: tile.glyph
            tint: tile.filled ? tile.foreground : tile.active ? tile.tint : Colors.fgDim
            width: tile.compact ? 18 : 22
            height: width
        }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: tile.compact ? 36 : 52
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Text {
                width: parent.width
                text: tile.title
                color: tile.foreground
                elide: Text.ElideRight
                font.family: Fonts.display
                font.pixelSize: tile.compact ? 10 : 13
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                text: tile.detail
                visible: !tile.compact
                color: tile.filled ? tile.foreground : Colors.fgDim
                opacity: tile.filled ? 0.88 : 0.72
                elide: Text.ElideRight
                font.family: Prefs.apple ? Fonts.display : Fonts.mono
                font.pixelSize: Fonts.captionSize
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { Sfx.tap(); tile.activated(); }
        }
    }

    component MeterRow: Row {
        property string glyph: ""
        property string title: ""
        property real value: -1
        property color tint: Colors.accent
        spacing: 8
        height: 24
        OutlineIcon {
            width: 18; height: 18
            anchors.verticalCenter: parent.verticalCenter
            name: parent.title === "CPU" ? "cpu" : parent.title === "GPU" ? "gpu" : "ram"
            fallback: parent.glyph
            tint: parent.tint
        }
        Text {
            width: 34
            anchors.verticalCenter: parent.verticalCenter
            text: parent.title
            color: Colors.fgDim
            font.family: Prefs.apple ? Fonts.display : Fonts.mono
            font.pixelSize: Fonts.captionSize
        }
        Rectangle {
            width: 132; height: 5; radius: 3
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.alpha(Colors.outline, 0.20)
            Rectangle {
                height: parent.height; radius: parent.radius
                width: parent.width * Math.max(0, Math.min(1, value / 100))
                color: tint
                Behavior on width { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.slow } }
            }
        }
        Text {
            width: 40
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: value < 0 ? "—" : Math.round(value) + "%"
            color: Colors.fg
            font.family: Prefs.apple ? Fonts.display : Fonts.mono
            font.pixelSize: Fonts.captionSize
        }
    }

    HyprlandFocusGrab {
        active: root.shown && !root.trayMenuOpen
        windows: [win]
        onCleared: if (!root.trayMenuOpen) Focus.closeOnBlur(function() { root.close(); })
    }

    PanelWindow {
        id: win
        WlrLayershell.namespace: "qs-hub"
        screen: Focus.screen
        visible: root.shown || root.retiring
        focusable: root.shown
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        // The desktop never animates when a side island opens.
        // All movement is local to the panel. No full-screen blur or glow.
        Rectangle {
            anchors.fill: parent
            color: root.shown ? (Prefs.apple ? Appearance.scrim : Qt.rgba(0, 0, 0, 0.18)) : "transparent"
            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Emerge {
            id: emerge
            card: card
            win: win
            open: root.shown
            cache: false
            cornerTo: Appearance.panelRadius
            originX: root.side === "left" ? 140 : width - 140
        }

        FocusScope {
            id: card
            width: Math.min(398, parent.width - 36)
            height: Math.min(parent.height - 90, root.side === "left" ? 665 : 635)
            y: Prefs.barAtTop ? 58 : parent.height - height - 58
            x: root.side === "left" ? 18 : parent.width - width - 18
            focus: true
            Keys.onEscapePressed: root.close()
            // A single GPU-friendly transform: no staged reveal, morph,
            // pause or off-panel comet. The entire panel animates together.
            opacity: emerge.on ? emerge.cardOpacity : (root.shown ? 1 : 0)
            scale: emerge.on ? 1 : (root.shown ? 1 : 0.985)
            transform: Translate {
                x: emerge.on ? emerge.dx : (root.shown ? 0 : (root.side === "left" ? -10 : 10))
                y: emerge.on ? emerge.dy : 0
                Behavior on x { enabled: !Motion.reducedMotion && (!emerge.on); NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
            }
            Behavior on opacity { enabled: !Motion.reducedMotion && (!emerge.on); NumberAnimation { duration: Motion.base } }
            Behavior on scale { enabled: !Motion.reducedMotion && (!emerge.on); NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
            Glass {
                anchors.fill: parent
                radius: Appearance.panelRadius
                elevation: 0
                tintOpacity: Prefs.apple ? 0.88 : 0.70   // unify iOS glass with centre island
                specular: false     // no constantly repainted pointer canvas
                grain: false
            }
            Rectangle {
                anchors.fill: parent
                radius: Appearance.panelRadius
                color: "transparent"
                border.width: Prefs.apple ? 1 : 1.3
                border.color: Appearance.panelEdge
                antialiasing: true
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                visible: !Prefs.apple
                radius: Math.max(0, Appearance.panelRadius - 4)
                color: "transparent"
                border.width: 1
                border.color: Colors.alpha(Colors.fg, 0.07)
                antialiasing: true
            }
            // No per-pointer blur layers. This static panel-only highlight
            // is rendered once and keeps the glass readable on any wallpaper.
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width * 0.56
                height: 1
                color: Colors.alpha(Colors.fg, 0.12)
            }

            Flickable {
                id: scroller
                z: 1
                anchors.fill: parent
                anchors.margins: 19
                contentWidth: width
                contentHeight: contentColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: contentColumn
                    width: scroller.width
                    spacing: 12

                    Row {
                        width: parent.width
                        height: 36
                        spacing: 10
                        Image {
                            width: 32; height: 32
                            source: "root:/assets/hyprhub-user-logo.png"
                            fillMode: Image.PreserveAspectFit
                            smooth: true; mipmap: true
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                text: root.side === "left" ? I18n.t("hub.titleLeft") : I18n.t("hub.titleRight")
                                color: Colors.fg; font.family: Fonts.display
                                font.pixelSize: Fonts.titleSize; font.weight: Font.DemiBold
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        radius: 1
                        color: Colors.alpha(Colors.outline, 0.32)
                        Rectangle {
                            anchors.left: parent.left
                            height: parent.height
                            width: parent.width * 0.28
                            color: Colors.alpha(root.side === "left" ? Colors.accentAlt : Colors.accent, 0.80)
                        }
                    }

                    Column {
                        width: parent.width
                        visible: root.side === "right"
                        spacing: 9
                        ActionTile {
                            width: parent.width
                            height: 56
                            iconName: "background"
                            title: I18n.t("background.title") + " — " + BackgroundApps.count
                            detail: ""
                            active: root.backgroundExpanded
                            onActivated: {
                                root.backgroundExpanded = !root.backgroundExpanded;
                                BackgroundApps.dismiss();
                            }
                        }
                        BackgroundAppsList {
                            width: parent.width
                            visible: root.backgroundExpanded
                            opacity: root.backgroundExpanded ? 1 : 0
                            Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                            hostWindow: win
                            onActivated: root.close()
                            onMenuOpened: { root.trayMenuOpen = true; menuGrabTimer.restart(); }
                        }
                    }

                    Grid {
                        visible: root.side === "right"
                        width: parent.width
                        columns: 2
                        spacing: 9
                        ActionTile {
                            width: (parent.width - 9) / 2
                            glyph: Network.glyph
                            title: "Wi-Fi"
                            iconName: "wifi"
                            detail: Network.connected ? Network.ssid : Network.radio ? I18n.t("hub.disconnected") : I18n.t("hub.off")
                            active: Network.connected
                            tint: Colors.good
                            onActivated: root.open("net", "wifi")
                        }
                        ActionTile {
                            width: (parent.width - 9) / 2
                            glyph: Bt.glyph
                            title: "Bluetooth"
                            iconName: "bluetooth"
                            detail: Bt.connectedCount > 0 ? Bt.label(Bt.primary) : Bt.powered ? I18n.t("hub.disconnected") : I18n.t("hub.off")
                            active: Bt.connectedCount > 0
                            tint: Colors.accentAlt
                            onActivated: root.open("net", "bt")
                        }
                        ActionTile {
                            width: (parent.width - 9) / 2
                            glyph: root.muted ? "󰝟" : "󰕾"
                            title: I18n.t("hub.audioOutput")
                            iconName: "volume"
                            detail: root.sinkLabel
                            active: !root.muted
                            onActivated: root.open("audio", "out")
                        }
                        ActionTile {
                            width: (parent.width - 9) / 2
                            glyph: "󰍬"
                            title: I18n.t("hub.microphone")
                            iconName: "mic"
                            detail: ""
                            onActivated: root.open("audio", "in")
                        }
                    }

                    ActionTile {
                        visible: root.side === "right"
                        width: parent.width
                        iconName: "record"
                        title: Recorder.active ? I18n.t("next.recordStop") : I18n.t("next.recordStart")
                        detail: Recorder.active ? Recorder.clock : ""
                        active: Recorder.active
                        tint: Colors.bad
                        onActivated: {
                            if (Recorder.active) Recorder.stop();
                            else Recorder.start(Focus.screen ? Focus.screen.name : "");
                        }
                    }
                    Text {
                        width: parent.width
                        visible: root.side === "right" && Recorder.error !== ""
                        text: Recorder.error; wrapMode: Text.WordWrap
                        color: Colors.bad; font.family: Fonts.display; font.pixelSize: Fonts.captionSize
                    }

                    Row {
                        width: parent.width
                        height: 32
                        spacing: 9
                        visible: root.side === "right"
                        Rectangle {
                            width: (parent.width - 9) / 2
                            height: 32; radius: 12
                            color: Colors.alpha(Network.radio ? Colors.good : Colors.surface2, Network.radio ? 0.20 : 0.70)
                            border.width: 1; border.color: Colors.alpha(Colors.outline, 0.23)
                            Row {
                                anchors.centerIn: parent; spacing: 7
                                OutlineIcon { name: "wifi"; fallback: Network.glyph; tint: Network.radio ? Colors.good : Colors.fgDim; width: 15; height: 15 }
                                Text { text: Network.busy ? "Wi-Fi ..." : Network.radio ? "Wi-Fi ON" : "Wi-Fi OFF"; color: Colors.fg; font.family: Fonts.display; font.pixelSize: Fonts.captionSize }
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !Network.busy
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { Sfx.tap(); Network.toggleRadio(); }
                            }
                        }
                        Rectangle {
                            width: (parent.width - 9) / 2
                            height: 32; radius: 12
                            color: Colors.alpha(Bt.powered ? Colors.accentAlt : Colors.surface2, Bt.powered ? 0.20 : 0.70)
                            border.width: 1; border.color: Colors.alpha(Colors.outline, 0.23)
                            Row {
                                anchors.centerIn: parent; spacing: 7
                                OutlineIcon { name: "bluetooth"; fallback: Bt.glyph; tint: Bt.powered ? Colors.accentAlt : Colors.fgDim; width: 15; height: 15 }
                                Text { text: !Bt.present ? "BT yo‘q" : Bt.powered ? "Bluetooth ON" : "Bluetooth OFF"; color: Colors.fg; font.family: Fonts.display; font.pixelSize: Fonts.captionSize }
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: Bt.present
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { Sfx.tap(); Bt.togglePower(); }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 36; radius: 12
                        visible: root.side === "right"
                        color: Colors.alpha(NightRead.active ? "#ff9b45" : Colors.surface2, NightRead.active ? 0.24 : 0.70)
                        border.width: 1
                        border.color: Colors.alpha(NightRead.active ? "#ff9b45" : Colors.outline, NightRead.active ? 0.55 : 0.23)
                        Row {
                            anchors.centerIn: parent; spacing: 8
                            OutlineIcon {
                                name: "moon"
                                fallback: "󰖔"
                                tint: NightRead.active ? "#ff9b45" : Colors.fgDim
                                width: 16; height: 16
                            }
                            Text {
                                text: NightRead.active
                                    ? ("Tungi o‘qish ON — " + NightRead.temp + "K")
                                    : "Tungi o‘qish OFF"
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.captionSize
                                font.weight: Font.DemiBold
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { Sfx.tap(); NightRead.toggle(); }
                        }
                    }

                    Column {
                        visible: root.side === "right"
                        width: parent.width
                        spacing: 10
                        Text {
                            text: I18n.t("hub.audioHeading") + " — " + root.sinkLabel
                            width: parent.width; elide: Text.ElideRight
                            color: Colors.fgDim; opacity: 0.72
                            font.family: Prefs.apple ? Fonts.display : Fonts.mono; font.pixelSize: Fonts.captionSize; font.letterSpacing: 1
                        }
                        Row {
                            width: parent.width; height: 26; spacing: 12
                            OutlineIcon {
                                width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter
                                name: "volume"; fallback: root.muted ? "󰝟" : "󰕾"; tint: Colors.accent
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: !!(root.sink && root.sink.audio)
                                    onClicked: root.sink.audio.muted = !root.sink.audio.muted
                                }
                            }
                            Slider {
                                width: parent.width - 74
                                anchors.verticalCenter: parent.verticalCenter
                                value: root.volume
                                silent: true
                                onMoved: function(v) {
                                    if (root.sink && root.sink.audio) {
                                        root.sink.audio.muted = false;
                                        root.sink.audio.volume = v;
                                    }
                                }
                            }
                            Text {
                                width: 36; anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                text: root.sink ? Math.round(root.volume * 100) + "%" : "—"
                                color: Colors.fg; font.family: Prefs.apple ? Fonts.display : Fonts.mono; font.pixelSize: Fonts.captionSize
                            }
                        }
                    }

                    Column {
                        visible: root.side === "right"
                        width: parent.width
                        spacing: 10
                        Text {
                            text: I18n.t("hub.brightness")
                            color: Colors.fgDim; opacity: 0.68
                            font.family: Prefs.apple ? Fonts.display : Fonts.mono; font.pixelSize: Fonts.captionSize; font.letterSpacing: 1
                        }
                        Row {
                            width: parent.width; height: 26; spacing: 12
                            OutlineIcon {
                                width: 20; height: 20; anchors.verticalCenter: parent.verticalCenter
                                name: "brightness"; fallback: "󰃠"; tint: Colors.accent
                            }
                            Slider {
                                width: parent.width - 74
                                anchors.verticalCenter: parent.verticalCenter
                                value: Brightness.value
                                step: 0.01
                                tint: Colors.accent
                                silent: true
                                opacity: Brightness.available ? 1 : 0.35
                                onMoved: function(v) { Brightness.set(v); }
                            }
                            Text {
                                width: 36; anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignRight
                                text: Brightness.available ? Math.round(Brightness.value * 100) + "%" : "—"
                                color: Colors.fg; font.family: Prefs.apple ? Fonts.display : Fonts.mono; font.pixelSize: Fonts.captionSize
                            }
                        }
                    }

                    Column {
                        visible: root.side === "left"
                        width: parent.width
                        spacing: 8
                        Text {
                            text: I18n.t("hub.resources")
                            color: Colors.fgDim; opacity: 0.7
                            font.family: Prefs.apple ? Fonts.display : Fonts.mono; font.pixelSize: Fonts.captionSize; font.letterSpacing: 1
                        }
                        MeterRow { glyph: "󱠓"; title: "CPU"; value: Sys.cpu < 0 ? -1 : Sys.cpu * 100; tint: Colors.accent }
                        MeterRow { glyph: "󰢮"; title: "GPU"; value: Sys.gpu < 0 ? -1 : Sys.gpu * 100; tint: Colors.accent }
                        MeterRow { glyph: "󰍛"; title: "RAM"; value: Sys.mem < 0 ? -1 : Sys.mem * 100; tint: Colors.fgDim }
                        Text {
                            text: I18n.t("hub.temperature") + (Sys.tempLabel !== "" ? (Sys.tempLabel.endsWith("°C") ? Sys.tempLabel : Sys.tempLabel.replace("°", "°C")) : I18n.t("hub.sensorNone"))
                            color: Colors.fgDim; font.family: Prefs.apple ? Fonts.display : Fonts.mono; font.pixelSize: Fonts.captionSize
                        }
                    }

                    Column {
                        visible: root.side === "left"
                        width: parent.width
                        spacing: 9

                        ActionTile {
                            width: parent.width
                            height: 52
                            iconName: "monitor"
                            glyph: "󰍹"
                            title: "Monitor"
                            detail: Displays.count + " ta ulangan" + (Displays.hasExternal ? " (HDMI faol)" : "")
                            active: root.monitorsExpanded
                            tint: Colors.accent
                            onActivated: {
                                root.monitorsExpanded = !root.monitorsExpanded;
                                if (root.monitorsExpanded) Displays.refresh();
                            }
                        }

                        Column {
                            visible: root.monitorsExpanded
                            opacity: root.monitorsExpanded ? 1 : 0
                            Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                            width: parent.width
                            spacing: 8

                            Row {
                                width: parent.width
                                spacing: 8
                                Text {
                                    width: parent.width - 36
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: I18n.t("hub.displayMode") + " — " + Displays.count
                                    color: Colors.fgDim; opacity: 0.72
                                    font.family: Prefs.apple ? Fonts.display : Fonts.mono
                                    font.pixelSize: Fonts.captionSize
                                    font.letterSpacing: 0.2
                                }
                                Rectangle {
                                    width: 26; height: 26; radius: 8
                                    color: refreshMonArea.containsMouse ? Colors.alpha(Colors.accent, 0.22) : Colors.alpha(Colors.surface2, 0.55)
                                    border.width: 1; border.color: Colors.alpha(Colors.outline, 0.24)
                                    Text {
                                        anchors.centerIn: parent
                                        text: "↻"
                                        color: Colors.fg
                                        font.family: Fonts.display
                                        font.pixelSize: 13
                                    }
                                    MouseArea {
                                        id: refreshMonArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { Sfx.tap(); Displays.refresh(); }
                                    }
                                }
                            }

                            // Layout presets (useful when HDMI is connected)
                        Grid {
                            width: parent.width
                            columns: 2
                            spacing: 6
                            Repeater {
                                model: [
                                    { key: "extend", label: I18n.t("hub.extend") },
                                    { key: "mirror", label: I18n.t("hub.mirror") },
                                    { key: "internal", label: I18n.t("hub.internalOnly") },
                                    { key: "external", label: I18n.t("hub.externalOnly") }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool activePreset: Displays.mode === modelData.key
                                    readonly property bool usable: !Displays.busy && (modelData.key === "internal" || modelData.key === "extend" || Displays.hasExternal)
                                    width: (parent.width - 6) / 2
                                    height: 32
                                    radius: 10
                                    opacity: usable ? 1 : 0.45
                                    color: Colors.alpha(activePreset ? Colors.accent : Colors.surface2, activePreset ? 0.24 : 0.56)
                                    border.width: 1
                                    border.color: Colors.alpha(activePreset ? Colors.accent : Colors.outline, activePreset ? 0.55 : 0.22)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: Colors.fg
                                        font.family: Fonts.display
                                        font.pixelSize: Fonts.captionSize
                                        font.weight: activePreset ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: parent.usable
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { Sfx.tap(); Displays.applyPreset(modelData.key); }
                                    }
                                }
                            }
                        }

                        // Connected monitors list
                        Repeater {
                            model: Displays.monitors
                            delegate: Rectangle {
                                id: monRow
                                required property var modelData
                                width: parent.width
                                height: 64
                                radius: 12
                                color: Colors.alpha(Colors.surface2, modelData.disabled ? 0.34 : 0.58)
                                border.width: 1
                                border.color: Colors.alpha(modelData.focused ? Colors.accent : Colors.outline, modelData.focused ? 0.48 : 0.22)

                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.right: monToggle.left
                                    anchors.rightMargin: 8
                                    anchors.top: parent.top
                                    anchors.topMargin: 8
                                    spacing: 6
                                    Rectangle {
                                        width: 8; height: 8; radius: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: monRow.modelData.disabled ? Colors.fgDim : Colors.good
                                    }
                                    Column {
                                        width: parent.width - 14
                                        spacing: 2
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: String(monRow.modelData.name || "")
                                            color: Colors.fg
                                            font.family: Fonts.display
                                            font.pixelSize: Fonts.captionSize
                                            font.weight: Font.DemiBold
                                        }
                                        Text {
                                            width: parent.width; elide: Text.ElideRight
                                            text: monRow.modelData.disabled
                                                ? "O‘chirilgan"
                                                : (monRow.modelData.width + "×" + monRow.modelData.height + " @ " + Math.round(monRow.modelData.refreshRate || 0) + "Hz")
                                            color: Colors.fgDim
                                            font.family: Fonts.mono
                                            font.pixelSize: 10
                                        }
                                    }
                                }

                                Rectangle {
                                    id: monToggle
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.top: parent.top
                                    anchors.topMargin: 8
                                    width: 48; height: 22; radius: 8
                                    color: Colors.alpha(monRow.modelData.disabled ? Colors.surface2 : Colors.good, monRow.modelData.disabled ? 0.7 : 0.24)
                                    border.width: 1
                                    border.color: Colors.alpha(monRow.modelData.disabled ? Colors.outline : Colors.good, 0.45)
                                    Text {
                                        anchors.centerIn: parent
                                        text: monRow.modelData.disabled ? "OFF" : "ON"
                                        color: Colors.fg
                                        font.family: Fonts.mono
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: !Displays.busy
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Sfx.tap();
                                            Displays.toggleMonitor(monRow.modelData.name, !!monRow.modelData.disabled, monRow.modelData.scale || 1);
                                        }
                                    }
                                }

                                // Scale quick buttons
                                Row {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 7
                                    spacing: 5
                                    Repeater {
                                        model: [1, 1.25, 1.5, 2]
                                        delegate: Rectangle {
                                            required property real modelData
                                            readonly property bool isCur: Math.abs((monRow.modelData.scale || 1) - modelData) < 0.05
                                            width: 36; height: 18; radius: 6
                                            color: Colors.alpha(isCur ? Colors.accent : Colors.bgAlt, isCur ? 0.30 : 0.55)
                                            border.width: 1
                                            border.color: Colors.alpha(isCur ? Colors.accent : Colors.outline, isCur ? 0.60 : 0.20)
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData + "×"
                                                color: Colors.fg
                                                font.family: Fonts.mono
                                                font.pixelSize: 9
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: !Displays.busy && !monRow.modelData.disabled
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    Sfx.tap();
                                                    Displays.setScale(monRow.modelData.name, modelData);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            visible: Displays.lastError !== ""
                            text: Displays.lastError
                            wrapMode: Text.WordWrap
                            color: Colors.bad
                            font.family: Fonts.display
                            font.pixelSize: Fonts.captionSize
                        }
                    }
                    }

                    Column {
                        width: parent.width
                        spacing: 8
                        Text {
                            text: I18n.t("hub.powerHeading")
                            color: Colors.fgDim; opacity: 0.7
                            font.family: Prefs.apple ? Fonts.display : Fonts.mono; font.pixelSize: Fonts.captionSize; font.letterSpacing: 1
                        }
                        Row {
                            width: parent.width
                            height: 38
                            spacing: 8
                            Repeater {
                                model: [
                                    { key: "power-saver", label: I18n.t("hub.powersave"), glyph: "󰌪" },
                                    { key: "balanced", label: I18n.t("hub.balanced"), glyph: "󰾅" },
                                    { key: "performance", label: I18n.t("hub.performance"), glyph: "󰓅" }
                                ]
                                Rectangle {
                                    id: profileChoice
                                    required property var modelData
                                    readonly property bool enabledMode: PowerProfile.available
                                        && (PowerProfile.supported.length === 0
                                            || PowerProfile.supported.indexOf(modelData.key) >= 0)
                                    width: (parent.width - 16) / 3
                                    height: 38
                                    radius: 13
                                    opacity: enabledMode ? 1 : 0.4
                                    color: Colors.alpha((PowerProfile.available && PowerProfile.active === modelData.key) ? Colors.accentSoft : Colors.surface2,
                                                        (PowerProfile.available && PowerProfile.active === modelData.key) ? 0.68 : 0.52)
                                    border.width: 1
                                    border.color: Colors.alpha((PowerProfile.available && PowerProfile.active === modelData.key) ? Colors.accent : Colors.outline, 0.32)
                                    Row {
                                        anchors.centerIn: parent; spacing: 4
                                        OutlineIcon {
                                            name: modelData.key === "power-saver" ? "leaf" : modelData.key === "balanced" ? "balanced" : "performance"
                                            fallback: modelData.glyph
                                            tint: Colors.accent
                                            width: 15; height: 15
                                        }
                                        Text { text: modelData.label; color: Colors.fg; font.family: Fonts.display; font.pixelSize: Fonts.captionSize }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: profileChoice.enabledMode
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: PowerProfile.setProfile(modelData.key)
                                    }
                                }
                            }
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            visible: !PowerProfile.available || PowerProfile.lastError !== ""
                            text: PowerProfile.lastError !== "" ? PowerProfile.lastError
                                : I18n.t("hub.powerUnavailable")
                            color: Colors.fgDim; font.family: Fonts.display; font.pixelSize: Fonts.captionSize
                        }
                    }

                    Column {
                        visible: root.side === "left"
                        width: parent.width
                        spacing: 10

                        Text {
                            text: I18n.t("hub.designHeading")
                            color: Colors.fgDim; opacity: 0.72
                            font.family: Prefs.apple ? Fonts.display : Fonts.mono
                            font.pixelSize: Fonts.captionSize
                            font.letterSpacing: 1
                        }

                        Row {
                            width: parent.width
                            height: 36
                            spacing: 8
                            Repeater {
                                model: [
                                    { key: "native", label: "Dusk Slate" },
                                    { key: "apple",  label: "Matte Graphite" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isCur: Prefs.design === modelData.key
                                    width: (parent.width - 8) / 2
                                    height: 36
                                    radius: 11
                                    color: Colors.alpha(isCur ? Colors.accent : Colors.surface2, isCur ? 0.24 : 0.56)
                                    border.width: 1
                                    border.color: Colors.alpha(isCur ? Colors.accent : Colors.outline, isCur ? 0.55 : 0.22)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: Colors.fg
                                        font.family: Fonts.display
                                        font.pixelSize: Fonts.captionSize
                                        font.weight: isCur ? Font.DemiBold : Font.Normal
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { Sfx.tap(); Prefs.set("design", modelData.key); }
                                    }
                                }
                            }
                        }

                        Text {
                            text: I18n.t("hub.quickSettingsHeading")
                            color: Colors.fgDim; opacity: 0.72
                            font.family: Prefs.apple ? Fonts.display : Fonts.mono
                            font.pixelSize: Fonts.captionSize
                            font.letterSpacing: 1
                        }

                        Grid {
                            width: parent.width
                            columns: 2
                            spacing: 8
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 52
                                iconName: "moon"; glyph: "󰖔"
                                title: I18n.t("hub.nightRead")
                                detail: ""
                                active: NightRead.active
                                tint: Colors.accentAlt
                                onActivated: NightRead.toggle()
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 52
                                iconName: "layout-grid"; glyph: "󰀻"
                                title: I18n.t("hub.dockPanel")
                                detail: ""
                                active: Prefs.dockEnabled
                                tint: Colors.accent
                                onActivated: Prefs.toggle("dockEnabled")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 52
                                iconName: "sliders-horizontal"; glyph: "󰒓"
                                title: I18n.t("hub.minimalMode")
                                detail: ""
                                active: Prefs.minimalMode
                                tint: Colors.accent
                                onActivated: Prefs.toggle("minimalMode")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 52
                                iconName: "panels-top-left"; glyph: "󰍜"
                                title: Prefs.barAtTop ? I18n.t("hub.barTop") : I18n.t("hub.barBottom")
                                detail: ""
                                active: !Prefs.barAtTop
                                tint: Colors.accent
                                onActivated: Prefs.set("barPosition", Prefs.barAtTop ? "bottom" : "top")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 52
                                iconName: "wind"; glyph: "󰑮"
                                title: I18n.t("hub.reducedMotion")
                                detail: ""
                                active: Prefs.reducedMotion
                                tint: Colors.good
                                onActivated: Prefs.toggle("reducedMotion")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 52
                                iconName: "volume"; glyph: "󰕾"
                                title: I18n.t("hub.uiSounds")
                                detail: ""
                                active: Prefs.uiSounds
                                tint: Colors.good
                                onActivated: Prefs.toggle("uiSounds")
                            }
                        }

                        Text {
                            text: I18n.t("hub.settingsSectionsHeading")
                            color: Colors.fgDim; opacity: 0.72
                            font.family: Prefs.apple ? Fonts.display : Fonts.mono
                            font.pixelSize: Fonts.captionSize
                            font.letterSpacing: 1
                        }

                        Grid {
                            width: parent.width
                            columns: 2
                            spacing: 8
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 50
                                iconName: "palette"; glyph: "󰏘"
                                title: I18n.t("hub.secLook")
                                detail: ""
                                onActivated: root.open("settings", "look")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 50
                                iconName: "panels-top-left"; glyph: "󰀻"
                                title: I18n.t("hub.secShell")
                                detail: ""
                                onActivated: root.open("settings", "shell")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 50
                                iconName: "eye"; glyph: "󰈈"
                                title: I18n.t("hub.secEyeCare")
                                detail: ""
                                onActivated: root.open("settings", "eyecare")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 50
                                iconName: "lock"; glyph: "󰌾"
                                title: I18n.t("hub.secLock")
                                detail: ""
                                onActivated: root.open("settings", "lock")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 50
                                iconName: "settings"; glyph: "󰒓"
                                title: I18n.t("hub.secSystem")
                                detail: ""
                                onActivated: root.open("settings", "system")
                            }
                            ActionTile {
                                width: (parent.width - 8) / 2; height: 50
                                iconName: "shield-check"; glyph: "󰚰"
                                title: I18n.t("hub.secHealth")
                                detail: ""
                                onActivated: root.open("settings", "health")
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        height: 54
                        spacing: 8
                        ActionTile {
                            width: (parent.width - 8) / 2
                            height: 54
                            iconName: "bell"
                            glyph: "󰂚"
                            title: I18n.t("hub.notifications")
                            detail: NotifHistory.unseen + " " + I18n.t("hub.newCount")
                            active: NotifHistory.unseen > 0
                            tint: Colors.accent
                            onActivated: root.open("notifications", "")
                        }
                        ActionTile {
                            width: (parent.width - 8) / 2
                            height: 54
                            iconName: "settings"
                            glyph: "󰧨"
                            title: I18n.t("settings.title")
                            detail: ""
                            onActivated: root.open("settings", "")
                        }
                    }

                    Grid {
                        visible: root.side === "right"
                        width: parent.width
                        columns: 3
                        spacing: 8
                        ActionTile {
                            width: (parent.width - 16) / 3; height: 54
                            glyph: "󰍉"; iconName: "search"; title: I18n.t("hub.apps"); detail: ""
                            onActivated: root.open("launcher", "")
                        }
                        ActionTile {
                            width: (parent.width - 16) / 3; height: 54
                            glyph: Power.glyph
                            iconName: "battery"
                            title: Power.present ? Power.percent + "%" : I18n.t("hub.mains")
                            detail: Power.timeLabel
                            active: Power.charging; tint: Colors.good
                            onActivated: root.open("battery", "")
                        }
                        ActionTile {
                            width: (parent.width - 16) / 3; height: 54
                            glyph: "󰐥"; iconName: "power"; title: I18n.t("hub.power"); detail: ""
                            tint: Colors.bad
                            onActivated: root.open("power", "")
                        }
                    }
                }
            }
        }
    }
}
