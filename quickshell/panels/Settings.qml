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
    property bool aboutOpen: false
    property string activeTab: "look"
    readonly property var navItems: [
        { id: "look",    glyph: "󰏘", uz: "Ko‘rinish",          en: "Appearance" },
        { id: "devices", glyph: "󰂯", uz: "Ovoz va qurilmalar", en: "Sound & Devices" },
        { id: "shell",   glyph: "󰀻", uz: "Panel va Island",    en: "Shell & Bar" },
        { id: "eyecare", glyph: "󰈈", uz: "Ko‘z himoyasi",      en: "Eye Care" },
        { id: "lock",    glyph: "󰌾", uz: "Qulf va ekran",      en: "Lock & Screen" },
        { id: "system",  glyph: "󰒓", uz: "Tizim va vositalar", en: "System & Tools" },
        { id: "health",  glyph: "󰚰", uz: "Zaxira va holat",    en: "Backup & Health" }
    ]
    function setTab(id) {
        if (root.activeTab === id) return;
        Sfx.tap();
        root.activeTab = id;
        scroll.contentY = 0;
    }
    property bool retiring: false
    signal openTool(string tool)
    function tool(name) { root.close(); root.openTool(name); }
    function externalTool(name) {
        Quickshell.execDetached(["bash", Quickshell.shellDir + "/scripts/open-settings-tool.sh", name]);
    }

    WeatherHold { active: root.shown }

    function toggle() { root.shown = !root.shown; }
    function close()  { root.aboutOpen = false; root.shown = false; }

    onShownChanged: {
        Sfx.panel(root.shown);
        if (root.shown) {
            retire.stop();
            root.retiring = false;
            healthControl.refresh();
            maintenanceControl.refreshVersions();
        } else {
            root.retiring = true;
            retire.restart();
        }
    }
    Timer { id: retire; interval: Appearance.closeMs + 40; onTriggered: root.retiring = false }

    readonly property string mono: Fonts.display

    HyprlandFocusGrab {
        active: root.shown
        windows: [win]
        onCleared: Focus.closeOnBlur(function() { root.close(); })
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-settings"
        WlrLayershell.layer: WlrLayer.Overlay

        screen: Focus.screen
        visible: root.shown || root.retiring
        focusable: true

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusiveZone: -1
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: Appearance.scrim
            opacity: root.shown ? 1 : 0
            Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.base } }

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Bloom {
            target: card
            amount: root.shown ? 0.20 : 0
        }

        Emerge {
            id: emerge
            card: card
            win: win
            open: root.shown
            cornerTo: Shape.modal
        }

        Glass {
            id: card

            anchors.centerIn: parent
            transform: Translate { x: emerge.dx; y: emerge.dy }
            width: Math.max(320, Math.min(820, parent.width - 36))
            height: Math.max(440, Math.min(parent.height - 40, 620))
            radius: Shape.modal
            elevation: 3
            edge: Colors.accent

            opacity: emerge.on ? emerge.cardOpacity : (root.shown ? 1 : 0)
            scale: emerge.on ? 1 : (root.shown ? 1 : 0.95)
            Behavior on opacity { enabled: !Motion.reducedMotion && (!emerge.on); NumberAnimation { duration: Motion.base } }
            Behavior on scale {
                enabled: !Motion.reducedMotion && (!emerge.on)
                SpringAnimation {
                    spring: Motion.panelSpring
                    damping: Motion.panelDamping
                    mass: Motion.panelMass
                    epsilon: 0.001
                }
            }

            Keys.onEscapePressed: { if (root.aboutOpen) root.aboutOpen = false; else root.close(); }

            Item {
                id: head

                anchors { top: parent.top; left: parent.left; right: parent.right }
                anchors.margins: 26
                height: 44

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 40
                        radius: Shape.chip
                        antialiasing: true
                        color: Qt.rgba(Colors.accent.r, Colors.accent.g,
                                       Colors.accent.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(Colors.accent.r, Colors.accent.g,
                                              Colors.accent.b, 0.30)

                        Text {
                            anchors.centerIn: parent
                            text: "HH"
                            color: Colors.accent
                            font.family: root.mono
                            font.pixelSize: Fonts.titleSize
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: "HyprHub Shell"
                            color: Colors.fg
                            font.family: Fonts.display
                            font.pixelSize: Fonts.titleSize
                        }

                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    HoldButton {
                        glyph: "󰩹"
                        tip: I18n.t("set.clearStats")
                        onConfirmed: Wellbeing.clear()
                    }

                    IconButton {
                        glyph: "󰋖"
                        tip: Prefs.language === "uz" ? "Dastur haqida va GitHub" : "About & GitHub"
                        tint: Colors.accentAlt
                        onActivated: {
                            Sfx.tap();
                            root.aboutOpen = !root.aboutOpen;
                        }
                    }

                    IconButton {
                        glyph: "󰄬"
                        tip: I18n.t("act.close")
                        tint: Colors.good
                        onActivated: root.close()
                    }
                }
            }

            // About / Info dialog opened by top-right ? button
            Rectangle {
                id: aboutBackdrop
                anchors.fill: parent
                z: 40
                radius: card.radius
                visible: root.aboutOpen
                color: Qt.rgba(0, 0, 0, 0.56)

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.aboutOpen = false
                }

                Rectangle {
                    id: aboutBox
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 48, 430)
                    height: aboutCol.implicitHeight + 40
                    radius: Shape.card
                    color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.96)
                    border.width: 1
                    border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.35)
                    antialiasing: true

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {} // Swallow clicks inside dialog
                    }

                    Column {
                        id: aboutCol
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 12

                        Row {
                            spacing: 12
                            Rectangle {
                                width: 42
                                height: 42
                                radius: Shape.chip
                                color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.35)
                                Text {
                                    anchors.centerIn: parent
                                    text: "HH"
                                    color: Colors.accent
                                    font.family: root.mono
                                    font.pixelSize: Fonts.titleSize
                                }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text {
                                    text: "HyprHub Shell v4.1.31"
                                    color: Colors.fg
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.titleSize
                                }
                                Text {
                                    text: Prefs.language === "uz" ? "Litsenziya: GPL-3.0" : "License: GPL-3.0"
                                    color: Colors.fgDim
                                    font.family: Fonts.sans
                                    font.pixelSize: Fonts.captionSize
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: Prefs.language === "uz"
                                ? "Hyprland uchun moslashuvchan (laptop va desktop PC) Quickshell interfeysi: Dynamic Island, macOS uslubidagi Dock, ko‘z himoyasi, avto-qulf, tungi o‘qish va xavfsiz tizim sozlamalari."
                                : "Adaptive Quickshell desktop shell for Hyprland (laptop and desktop PC) with Dynamic Island, macOS-style Dock, Eye Care, auto-lock, night reading, and safe system settings."
                            color: Colors.fg
                            font.family: Fonts.sans
                            font.pixelSize: Fonts.bodySize
                        }

                        Rectangle {
                            width: parent.width
                            height: 38
                            radius: Shape.chip
                            color: ghHover.hovered
                                ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.28)
                                : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.45)

                            Text {
                                anchors.centerIn: parent
                                text: "GitHub: github.com/hyprHub/quickshell" // i18n-ignore
                                color: Colors.accent
                                font.family: Fonts.sans
                                font.pixelSize: Fonts.bodySize
                                font.weight: Font.Medium
                            }
                            HoverHandler { id: ghHover }
                            TapHandler {
                                onTapped: {
                                    Sfx.tap();
                                    Quickshell.execDetached(["xdg-open", "https://github.com/hyprHub/quickshell"]);
                                }
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            spacing: 8

                            Rectangle {
                                width: guideBtnTxt.implicitWidth + 24
                                height: 32
                                radius: Shape.chip
                                color: guideBtnHover.hovered
                                    ? Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.14)
                                    : Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.08)
                                Text {
                                    id: guideBtnTxt
                                    anchors.centerIn: parent
                                    text: Prefs.language === "uz" ? "Qo‘llanma" : "Guide"
                                    color: Colors.fg
                                    font.family: Fonts.sans
                                    font.pixelSize: Fonts.bodySize - 1
                                }
                                HoverHandler { id: guideBtnHover }
                                TapHandler {
                                    onTapped: {
                                        Sfx.tap();
                                        root.close();
                                        Hyprland.dispatch("global quickshell:guide");
                                    }
                                }
                            }

                            Rectangle {
                                width: closeBtnTxt.implicitWidth + 24
                                height: 32
                                radius: Shape.chip
                                color: closeBtnHover.hovered
                                    ? Qt.rgba(Colors.good.r, Colors.good.g, Colors.good.b, 0.28)
                                    : Qt.rgba(Colors.good.r, Colors.good.g, Colors.good.b, 0.16)
                                Text {
                                    id: closeBtnTxt
                                    anchors.centerIn: parent
                                    text: Prefs.language === "uz" ? "Yopish" : "Close"
                                    color: Colors.good
                                    font.family: Fonts.sans
                                    font.pixelSize: Fonts.bodySize - 1
                                }
                                HoverHandler { id: closeBtnHover }
                                TapHandler {
                                    onTapped: {
                                        Sfx.tap();
                                        root.aboutOpen = false;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Subtle top divider under header
            Rectangle {
                id: headDivider
                anchors { top: head.bottom; left: parent.left; right: parent.right }
                anchors.topMargin: 8
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                height: 1
                color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.16)
            }

            // Left category sidebar (collapses cleanly to icons on narrow windows)
            Item {
                id: sidebar
                readonly property bool compact: card.width < 560
                anchors { top: headDivider.bottom; left: parent.left; bottom: parent.bottom }
                anchors.topMargin: 12
                anchors.leftMargin: 12
                anchors.bottomMargin: 14
                width: compact ? 52 : 196

                Column {
                    anchors.fill: parent
                    spacing: 4

                    Repeater {
                        model: root.navItems

                        Rectangle {
                            id: navBtn
                            required property var modelData
                            readonly property bool active: root.activeTab === modelData.id

                            width: sidebar.width
                            height: 38
                            radius: Shape.chip
                            color: active
                                ? Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.14)
                                : navHover.hovered
                                    ? Qt.rgba(Colors.fg.r, Colors.fg.g, Colors.fg.b, 0.05)
                                    : "transparent"
                            Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.fast } }

                            // Quiet left indicator bar for active category
                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 3
                                height: navBtn.active ? 18 : 0
                                radius: 2
                                color: Colors.accent
                                Behavior on height { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: sidebar.compact ? 0 : 14
                                anchors.right: parent.right
                                anchors.rightMargin: sidebar.compact ? 0 : 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: sidebar.compact ? parent.width : 18
                                    horizontalAlignment: Text.AlignHCenter
                                    text: navBtn.modelData.glyph
                                    color: navBtn.active ? Colors.accent : Colors.fgDim
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.headingSize - 1
                                }

                                Text {
                                    visible: !sidebar.compact
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 28
                                    text: Prefs.language === "uz" ? navBtn.modelData.uz : navBtn.modelData.en
                                    color: navBtn.active ? Colors.fg : Colors.fgDim
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.bodySize - 1
                                    font.weight: navBtn.active ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }
                            }

                            HoverHandler { id: navHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: root.setTab(navBtn.modelData.id) }
                        }
                    }
                }
            }

            // Quiet hairline vertical divider
            Rectangle {
                id: sideDivider
                anchors { top: headDivider.bottom; bottom: parent.bottom; left: sidebar.right }
                anchors.topMargin: 12
                anchors.bottomMargin: 16
                anchors.leftMargin: 10
                width: 1
                color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.16)
            }

            Flickable {
                id: scroll

                anchors { top: headDivider.bottom; left: sideDivider.right; right: parent.right;
                          bottom: parent.bottom }
                anchors.topMargin: 16
                anchors.leftMargin: 22
                anchors.rightMargin: 22
                anchors.bottomMargin: 22

                clip: true
                contentHeight: body.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: body

                    width: scroll.width
                    spacing: 18

                    SettingsSection {
                        visible: root.activeTab === "health"
                        width: parent.width
                        glyph: "󰒓"
                        title: I18n.t("next.maintenance")
                        SettingsMaintenance { id: maintenanceControl; width: parent.width }
                    }

                    // A single control center for the already-present editors
                    // and real desktop backends. Existing Settings options follow.
                    SettingsSection {
                        visible: root.activeTab === "shell"
                        width: parent.width
                        glyph: "󰧨"
                        title: I18n.t("settings.title")

                        SettingsAction {
                            width: parent.width
                            glyph: "󰕮"
                            label: I18n.t("settings.islands")
                            detail: I18n.t("settings.islandsDetail")
                            onTriggered: root.tool("islands")
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰄶"
                            label: I18n.t("settings.bar")
                            detail: I18n.t("settings.barDetail")
                            onTriggered: root.tool("bar")
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰌌"
                            label: I18n.t("settings.shortcuts")
                            detail: I18n.t("settings.shortcutsDetail")
                            onTriggered: root.tool("guide")
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "devices"
                        width: parent.width
                        glyph: "󰂱"
                        title: I18n.t("settings.devices")

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("settings.autoroute")
                            hint: I18n.t("settings.autorouteHint")
                            checked: Prefs.btAutoRoute
                            onToggled: (value) => Prefs.set("btAutoRoute", value)
                        }
                        Text {
                            width: parent.width
                            text: I18n.t("settings.audioCurrent") + ": "
                                + (Pipewire.defaultAudioSink
                                    ? (Pipewire.defaultAudioSink.description || Pipewire.defaultAudioSink.name)
                                    : I18n.t("settings.audioNone"))
                            color: Colors.fgDim
                            wrapMode: Text.WordWrap
                            font.family: root.mono
                            font.pixelSize: Fonts.captionSize
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰕾"
                            label: I18n.t("settings.audioOutput")
                            detail: I18n.t("settings.audioDetail")
                            onTriggered: root.tool("audio")
                        }
                        Text {
                            width: parent.width
                            visible: Bt.routeResult !== ""
                            text: I18n.t("settings.audioProblem") + ": " + Bt.routeResult
                            color: Bt.error !== "" ? Colors.bad : Colors.fgDim
                            wrapMode: Text.WordWrap
                            font.family: root.mono
                            font.pixelSize: Fonts.captionSize
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰄢"
                            label: I18n.t("settings.audioRetry")
                            onTriggered: Bt.retryAudio()
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰕾"
                            label: I18n.t("settings.volumeControl")
                            onTriggered: root.externalTool("audio")
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰂱"
                            label: I18n.t("settings.btManager")
                            onTriggered: root.externalTool("bluetooth")
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰖩"
                            label: I18n.t("settings.netManager")
                            onTriggered: root.externalTool("network")
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "eyecare"
                        width: parent.width
                        glyph: "󰖔"
                        title: I18n.t("isle.src.night")

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("isle.src.night")
                            checked: NightRead.active
                            onToggled: (value) => NightRead.setActive(value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6

                            Row {
                                width: parent.width

                                Text {
                                    width: parent.width - 70
                                    text: I18n.t("set.ec.tempRange")
                                    color: Colors.fgDim
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }

                                Text {
                                    width: 70
                                    horizontalAlignment: Text.AlignRight
                                    text: NightRead.temp + "K"
                                    color: NightRead.active ? "#ff9b45" : Colors.fg
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                    font.weight: Font.DemiBold
                                }
                            }

                            Slider {
                                width: parent.width
                                value: Math.max(0, Math.min(1, (NightRead.temp - 2200) / 3300))
                                onMoved: (value) => NightRead.setTemp(Math.round((2200 + value * 3300) / 100) * 100)
                            }
                        }

                        Row {
                            width: parent.width
                            spacing: 8

                            Repeater {
                                model: [
                                    { k: 2700, label: I18n.t("set.ec.warm") },
                                    { k: 3200, label: I18n.t("set.ec.normal") },
                                    { k: 4200, label: I18n.t("set.ec.mild") }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: (parent.width - 16) / 3
                                    height: 30
                                    radius: Shape.chip
                                    color: Math.abs(NightRead.temp - modelData.k) < 50
                                        ? Colors.alpha("#ff9b45", 0.25)
                                        : Colors.alpha(Colors.surface2, 0.55)
                                    border.width: 1
                                    border.color: Math.abs(NightRead.temp - modelData.k) < 50
                                        ? Colors.alpha("#ff9b45", 0.65)
                                        : Colors.alpha(Colors.outline, 0.22)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: Colors.fg
                                        font.family: root.mono
                                        font.pixelSize: Fonts.captionSize
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: { Sfx.tap(); NightRead.setTemp(modelData.k); }
                                    }
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            text: I18n.t("set.ec.backend") + ": " + (NightRead.backend !== "" ? NightRead.backend : "QML overlay (amber)")
                            color: Colors.fgDim
                            font.family: root.mono
                            font.pixelSize: Fonts.captionSize
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "eyecare"
                        width: parent.width
                        glyph: "󰈈"
                        title: I18n.t("set.ec.title")

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.ec.breaks")
                            checked: EyeCare.enabled
                            onToggled: (value) => EyeCare.setEnabled(value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            visible: EyeCare.enabled

                            Row {
                                width: parent.width
                                Text {
                                    width: parent.width - 110
                                    text: EyeCare.inBreak ? "Tanaffus davom etmoqda" : "Ish vaqti"
                                    color: Colors.fgDim
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }
                                Text {
                                    width: 110
                                    horizontalAlignment: Text.AlignRight
                                    text: EyeCare.inBreak
                                        ? EyeCare.breakClock
                                        : (EyeCare.elapsedClock + " / " + EyeCare.workClock)
                                    color: EyeCare.inBreak ? Colors.accent : Colors.fg
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                    font.weight: Font.DemiBold
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 5
                                radius: 3
                                color: Colors.alpha(Colors.outline, 0.22)
                                Rectangle {
                                    height: parent.height
                                    radius: parent.radius
                                    width: parent.width * EyeCare.progress
                                    color: Colors.accent
                                    Behavior on width {
                                        enabled: !Motion.reducedMotion
                                        NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            visible: EyeCare.enabled
                            Text {
                                text: I18n.t("set.ec.workMin")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [25, 45, 50, 60, 90]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: (parent.width - 24) / 5
                                        height: 30
                                        radius: Shape.chip
                                        color: EyeCare.workMinutes === modelData
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: EyeCare.workMinutes === modelData
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData + "m"
                                            color: Colors.fg
                                            font.family: root.mono
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); EyeCare.setWorkMinutes(modelData); }
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            visible: EyeCare.enabled
                            Text {
                                text: I18n.t("set.ec.breakMin")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [3, 5, 10]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: (parent.width - 12) / 3
                                        height: 30
                                        radius: Shape.chip
                                        color: EyeCare.breakMinutes === modelData
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: EyeCare.breakMinutes === modelData
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData + " daq"
                                            color: Colors.fg
                                            font.family: root.mono
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); EyeCare.setBreakMinutes(modelData); }
                                        }
                                    }
                                }
                            }
                        }

                        SettingsToggle {
                            width: parent.width
                            visible: EyeCare.enabled
                            title: I18n.t("set.ec.lockOnBreak")
                            checked: EyeCare.lockOnBreak
                            onToggled: (value) => EyeCare.setLockOnBreak(value)
                        }

                        Row {
                            width: parent.width
                            visible: EyeCare.enabled
                            spacing: 8
                            Repeater {
                                model: [
                                    { key: "break", label: I18n.t("set.ec.btnBreak") },
                                    { key: "snooze", label: I18n.t("set.ec.btnSnooze") },
                                    { key: "reset", label: I18n.t("set.ec.btnReset") }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    width: (parent.width - 16) / 3
                                    height: 32
                                    radius: Shape.chip
                                    color: Colors.alpha(Colors.surface2, 0.65)
                                    border.width: 1
                                    border.color: Colors.alpha(Colors.outline, 0.25)
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: Colors.fg
                                        font.family: Fonts.display
                                        font.pixelSize: Fonts.captionSize
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Sfx.tap();
                                            if (modelData.key === "break") EyeCare.startBreak();
                                            else if (modelData.key === "snooze") EyeCare.snooze(5);
                                            else EyeCare.resetTimer();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "lock"
                        width: parent.width
                        glyph: "󰌾"
                        title: I18n.t("set.lk.title")

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.autoLock")
                            checked: LockConfig.idleEnabled
                            onToggled: (value) => LockConfig.setIdleEnabled(value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            visible: LockConfig.idleEnabled
                            Text {
                                text: I18n.t("set.lk.lockAfter")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 5
                                Repeater {
                                    model: [1, 2, 3, 5, 10, 15, 30]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: (parent.width - 30) / 7
                                        height: 30
                                        radius: Shape.chip
                                        color: LockConfig.lockMinutes === modelData
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: LockConfig.lockMinutes === modelData
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData + "m"
                                            color: Colors.fg
                                            font.family: root.mono
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); LockConfig.setLockMinutes(modelData); }
                                        }
                                    }
                                }
                            }
                        }

                        SettingsToggle {
                            width: parent.width
                            visible: LockConfig.idleEnabled
                            title: I18n.t("set.lk.dpms")
                            checked: LockConfig.dpmsEnabled
                            onToggled: (value) => LockConfig.setDpmsEnabled(value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            visible: LockConfig.idleEnabled && LockConfig.dpmsEnabled
                            Text {
                                text: I18n.t("set.lk.dpmsAfter")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [1, 2, 5, 10]
                                    delegate: Rectangle {
                                        required property int modelData
                                        readonly property int targetMin: LockConfig.lockMinutes + modelData
                                        width: (parent.width - 18) / 4
                                        height: 30
                                        radius: Shape.chip
                                        color: LockConfig.screenOffMinutes === targetMin
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: LockConfig.screenOffMinutes === targetMin
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: targetMin + " daq"
                                            color: Colors.fg
                                            font.family: root.mono
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); LockConfig.setScreenOffMinutes(targetMin); }
                                        }
                                    }
                                }
                            }
                        }

                        SettingsToggle {
                            width: parent.width
                            visible: LockConfig.idleEnabled
                            title: I18n.t("set.lk.dim")
                            checked: LockConfig.dimEnabled
                            onToggled: (value) => LockConfig.setDimEnabled(value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            visible: LockConfig.idleEnabled && LockConfig.dimEnabled
                            Text {
                                text: I18n.t("set.lk.dimBefore")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [30, 60, 90]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: (parent.width - 12) / 3
                                        height: 30
                                        radius: Shape.chip
                                        color: LockConfig.dimLeadSec === modelData
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: LockConfig.dimLeadSec === modelData
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData + " s"
                                            color: Colors.fg
                                            font.family: root.mono
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); LockConfig.setDimLeadSec(modelData); }
                                        }
                                    }
                                }
                            }
                        }

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.lockSleep")
                            checked: LockConfig.lockBeforeSleep
                            onToggled: (value) => LockConfig.setLockBeforeSleep(value)
                        }

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.afterSleep")
                            checked: LockConfig.lockOnWake
                            onToggled: (value) => LockConfig.setLockOnWake(value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            Text {
                                text: I18n.t("set.lk.bg")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [
                                        { key: "screenshot", label: I18n.t("set.lk.bgShot") },
                                        { key: "wallpaper", label: I18n.t("set.lk.bgWall") },
                                        { key: "solid", label: I18n.t("set.lk.bgSolid") }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        width: (parent.width - 12) / 3
                                        height: 30
                                        radius: Shape.chip
                                        color: LockConfig.bgMode === modelData.key
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: LockConfig.bgMode === modelData.key
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: Colors.fg
                                            font.family: Fonts.display
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); LockConfig.setBgMode(modelData.key); }
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            visible: LockConfig.bgMode !== "solid"
                            Text {
                                text: I18n.t("set.lk.blur")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [0, 2, 3, 4]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: (parent.width - 18) / 4
                                        height: 30
                                        radius: Shape.chip
                                        color: LockConfig.blurPasses === modelData
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: LockConfig.blurPasses === modelData
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData === 0 ? "Yo‘q" : (modelData + "x")
                                            color: Colors.fg
                                            font.family: root.mono
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); LockConfig.setBlurPasses(modelData); }
                                        }
                                    }
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            Text {
                                text: I18n.t("set.lk.clockSize")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: [64, 76, 86, 98]
                                    delegate: Rectangle {
                                        required property int modelData
                                        width: (parent.width - 18) / 4
                                        height: 30
                                        radius: Shape.chip
                                        color: LockConfig.clockSize === modelData
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: LockConfig.clockSize === modelData
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData + "px"
                                            color: Colors.fg
                                            font.family: root.mono
                                            font.pixelSize: Fonts.captionSize
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); LockConfig.setClockSize(modelData); }
                                        }
                                    }
                                }
                            }
                        }

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.localDate")
                            checked: LockConfig.showDate
                            onToggled: (value) => LockConfig.setShowDate(value)
                        }
                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.user")
                            checked: LockConfig.showUser
                            onToggled: (value) => LockConfig.setShowUser(value)
                        }
                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.battery")
                            checked: LockConfig.showBattery
                            onToggled: (value) => LockConfig.setShowBattery(value)
                        }
                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.kbLayout")
                            checked: LockConfig.showLayout
                            onToggled: (value) => LockConfig.setShowLayout(value)
                        }
                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.lk.anims")
                            checked: LockConfig.animationsEnabled
                            onToggled: (value) => LockConfig.setAnimationsEnabled(value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            Text {
                                text: I18n.t("set.lk.placeholder")
                                color: Colors.fgDim
                                font.family: root.mono
                                font.pixelSize: Fonts.captionSize
                            }
                            Row {
                                width: parent.width
                                spacing: 6
                                Repeater {
                                    model: ["Parolni kiriting", "Kodingiz", "Qulf ochish"]
                                    delegate: Rectangle {
                                        required property string modelData
                                        width: (parent.width - 12) / 3
                                        height: 30
                                        radius: Shape.chip
                                        color: LockConfig.placeholder === modelData
                                            ? Colors.alpha(Colors.accent, 0.24)
                                            : Colors.alpha(Colors.surface2, 0.55)
                                        border.width: 1
                                        border.color: LockConfig.placeholder === modelData
                                            ? Colors.alpha(Colors.accent, 0.62)
                                            : Colors.alpha(Colors.outline, 0.22)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: Colors.fg
                                            font.family: Fonts.display
                                            font.pixelSize: Fonts.captionSize
                                            elide: Text.ElideRight
                                            width: parent.width - 10
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: { Sfx.tap(); LockConfig.setPlaceholder(modelData); }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            width: parent.width
                            visible: LockConfig.lastError !== "" || LockConfig.statusText !== ""
                            text: LockConfig.lastError !== "" ? LockConfig.lastError : LockConfig.statusText
                            color: LockConfig.lastError !== "" ? Colors.bad : (LockConfig.dirty ? Colors.accent : Colors.fgDim)
                            font.family: Fonts.display
                            font.pixelSize: Fonts.captionSize
                            wrapMode: Text.Wrap
                        }

                        Row {
                            width: parent.width
                            spacing: 8
                            Rectangle {
                                width: (parent.width - 16) / 3
                                height: 32
                                radius: Shape.chip
                                opacity: LockConfig.applying ? 0.55 : 1.0
                                color: LockConfig.dirty
                                    ? Colors.alpha(Colors.accent, 0.28)
                                    : Colors.alpha(Colors.surface2, 0.65)
                                border.width: 1
                                border.color: LockConfig.dirty
                                    ? Colors.alpha(Colors.accent, 0.70)
                                    : Colors.alpha(Colors.outline, 0.25)
                                Text {
                                    anchors.centerIn: parent
                                    text: LockConfig.applying ? "..." : "Qo‘llash"
                                    color: Colors.fg
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.captionSize
                                    font.weight: LockConfig.dirty ? Font.DemiBold : Font.Normal
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !LockConfig.applying
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Sfx.tap(); LockConfig.apply(); }
                                }
                            }
                            Rectangle {
                                width: (parent.width - 16) / 3
                                height: 32
                                radius: Shape.chip
                                color: Colors.alpha(Colors.surface2, 0.65)
                                border.width: 1
                                border.color: Colors.alpha(Colors.outline, 0.25)
                                Text {
                                    anchors.centerIn: parent
                                    text: I18n.t("set.lk.lockNow")
                                    color: Colors.fg
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.captionSize
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Sfx.tap(); LockConfig.lockNow(); }
                                }
                            }
                            Rectangle {
                                width: (parent.width - 16) / 3
                                height: 32
                                radius: Shape.chip
                                opacity: LockConfig.applying ? 0.55 : 1.0
                                color: Colors.alpha(Colors.surface2, 0.65)
                                border.width: 1
                                border.color: Colors.alpha(Colors.outline, 0.25)
                                Text {
                                    anchors.centerIn: parent
                                    text: I18n.t("set.lk.defaults")
                                    color: Colors.fg
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.captionSize
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !LockConfig.applying
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { Sfx.tap(); LockConfig.resetDefaults(); }
                                }
                            }
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "system"
                        width: parent.width
                        glyph: "󰍹"
                        title: I18n.t("settings.tools")
                        SettingsAction {
                            width: parent.width
                            glyph: "󰏘"
                            label: I18n.t("settings.appearance")
                            onTriggered: root.externalTool("appearance")
                        }
                        SettingsAction {
                            width: parent.width
                            glyph: "󰍹"
                            label: I18n.t("settings.displays")
                            onTriggered: root.externalTool("displays")
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "look"
                        width: parent.width
                        glyph: "󰸌"
                        title: I18n.t("set.secLook")

                        SettingsChoice {
                            width: parent.width
                            label: I18n.t("set.design")
                            current: Prefs.design
                            options: [
                                { value: "native", label: I18n.t("set.designNative") },
                                { value: "apple", label: I18n.t("set.designApple") }
                            ]
                            onPicked: (value) => Prefs.set("design", value)
                        }

                        SettingsChoice {
                            width: parent.width
                            label: I18n.t("set.font")
                            current: Prefs.fontDisplay
                            options: Fonts.displayChoices
                            onPicked: (value) => Prefs.set("fontDisplay", value)
                        }

                        SettingsChoice {
                            width: parent.width
                            label: I18n.t("set.barPosition")
                            current: Prefs.barPosition
                            options: [
                                { value: "top", label: I18n.t("set.barTop") },
                                { value: "bottom", label: I18n.t("set.barBottom") }
                            ]
                            onPicked: (value) => Prefs.set("barPosition", value)
                        }

                        SettingsChoice {
                            width: parent.width
                            label: I18n.t("set.osd")
                            current: Prefs.osdStyle
                            // Centre island is the one and only OSD surface.
                            options: [{ value: "island", label: I18n.t("set.osdIsland") }]
                            onPicked: (value) => Prefs.set("osdStyle", value)
                        }

                        SettingsChoice {
                            width: parent.width
                            label: I18n.t("set.launcherMode")
                            current: Prefs.launcherMode
                            options: [
                                { value: "auto", label: I18n.t("set.launcherAuto") },
                                { value: "island", label: I18n.t("set.launcherIsland") },
                                { value: "panel", label: I18n.t("set.launcherPanel") }
                            ]
                            onPicked: (value) => Prefs.set("launcherMode", value)
                        }

                        SettingsChoice {
                            width: parent.width
                            label: I18n.t("set.language")
                            current: Prefs.language
                            options: [
                                { value: "uz", label: "o‘zbekcha" },
                                { value: "en", label: "english" }
                            ]
                            onPicked: (value) => Prefs.set("language", value)
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "look"
                        width: parent.width
                        glyph: "󰇄"
                        title: I18n.t("set.secDesk")

                        Repeater {
                            model: [
                                { key: "widgetsEnabled",      title: I18n.t("set.widgets"),  hint: I18n.t("set.widgetsHint") },
                                { key: "dockEnabled",         title: I18n.t("set.dock"),     hint: I18n.t("set.dockHint") },
                                { key: "quickActionsEnabled", title: I18n.t("set.quick"),    hint: I18n.t("set.quickHint") },
                                { key: "drawEnabled",         title: I18n.t("set.draw"),     hint: I18n.t("set.drawHint") },
                                { key: "greetingEnabled",     title: I18n.t("set.greeting"), hint: I18n.t("set.greetingHint") }
                            ]

                            SettingsToggle {
                                required property var modelData
                                width: parent.width
                                title: modelData.title
                                hint: modelData.hint
                                checked: Prefs[modelData.key]
                                onToggled: (value) => Prefs.set(modelData.key, value)
                            }
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "look"
                        width: parent.width
                        glyph: "󰀻"
                        title: Prefs.language === "uz" ? "Ikon mavzusi" : "Icon theme"
                        IconSettings { width: parent.width }
                    }

                    SettingsSection {
                        visible: root.activeTab === "look"
                        width: parent.width
                        glyph: "󰍽"
                        title: I18n.t("settings.cursor")
                        CursorSettings { width: parent.width }
                    }

                    SettingsSection {
                        visible: root.activeTab === "devices"
                        width: parent.width
                        glyph: "󰕾"
                        title: I18n.t("set.secSound")

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.sfx")
                            hint: I18n.t("set.sfxHint")
                            checked: Prefs.sfxEnabled
                            onToggled: (value) => Prefs.set("sfxEnabled", value)
                        }

                        Column {
                            width: parent.width
                            spacing: 10

                            Row {
                                width: parent.width

                                Text {
                                    text: I18n.t("set.volume")
                                    color: Colors.fgDim
                                    opacity: 0.7
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }

                                Item { width: parent.width - 190; height: 1 }

                                Text {
                                    text: Math.round(Prefs.sfxVolume * 100) + "%"
                                    color: Colors.fg
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }
                            }

                            Slider {
                                width: parent.width
                                value: Prefs.sfxVolume
                                onMoved: (value) => Prefs.set("sfxVolume", value)
                            }
                        }

                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.uiSounds")
                            checked: Prefs.uiSounds
                            onToggled: (value) => Prefs.set("uiSounds", value)
                        }
                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.notificationSounds")
                            checked: Prefs.notificationSounds
                            onToggled: (value) => Prefs.set("notificationSounds", value)
                        }
                        SettingsAction {
                            width: parent.width
                            label: I18n.t("set.previewSound")
                            onTriggered: Sfx.timerPreview("chime")
                        }
                        Text {
                            visible: Sfx.lastError !== ""
                            text: Sfx.lastError
                            width: parent.width
                            wrapMode: Text.Wrap
                            color: Colors.fgDim
                            font.family: Fonts.display
                            font.pixelSize: Fonts.captionSize
                        }

                        SettingsChoice {
                            width: parent.width
                            label: I18n.t("set.tone")
                            current: Prefs.notifySound
                            options: [
                                { value: "Sine", label: "sine" },
                                { value: "Botanica", label: "botanica" },
                                { value: "Progress", label: "progress" }
                            ]
                            onPicked: (value) => {
                                Prefs.set("notifySound", value);
                                Sfx.notify();
                            }
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "system"
                        width: parent.width
                        glyph: "󰍛"
                        title: I18n.t("set.secSystem")

                        Repeater {
                            model: [
                                { key: "wellbeingEnabled", title: I18n.t("set.screentime"), hint: I18n.t("set.screentimeHint") },
                                { key: "polkitEnabled",    title: I18n.t("set.polkit"),     hint: I18n.t("set.polkitHint") },
                                { key: "idleEnabled",      title: I18n.t("set.idle"),       hint: I18n.t("set.idleHint") }
                            ]

                            SettingsToggle {
                                required property var modelData
                                width: parent.width
                                title: modelData.title
                                hint: modelData.hint
                                checked: Prefs[modelData.key]
                                onToggled: (value) => Prefs.set(modelData.key, value)
                            }
                        }


                        SettingsToggle {
                            width: parent.width
                            mono: root.mono
                            title: I18n.t("set.weather")
                            hint: I18n.t("set.weatherHint")
                            checked: Prefs.weatherEnabled
                            onToggled: (value) => Prefs.set("weatherEnabled", value)
                        }

                        Column {
                            width: parent.width
                            spacing: 6
                            opacity: Prefs.weatherEnabled ? 1 : 0.35

                            Row {
                                width: parent.width

                                Text {
                                    text: I18n.t("set.weatherEvery")
                                    color: Colors.fgDim
                                    opacity: 0.7
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }

                                Item { width: parent.width - 190; height: 1 }

                                Text {
                                    text: Prefs.weatherEveryMin + I18n.t("set.minShort")
                                    color: Colors.fg
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }
                            }

                            Slider {
                                width: parent.width
                                enabled: Prefs.weatherEnabled
                                value: (Prefs.weatherEveryMin - 15) / 165
                                onMoved: (value) => Prefs.set(
                                    "weatherEveryMin",
                                    Math.round(15 + value * 165))
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: 8

                            Row {
                                width: parent.width

                                Text {
                                    text: I18n.t("set.place")
                                    color: Colors.fgDim
                                    opacity: 0.7
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }

                                Item { width: parent.width - 230; height: 1 }

                                Text {
                                    text: Weather.ready && Weather.city !== ""
                                        ? Weather.city.toLowerCase() + "  "
                                          + Math.round(Weather.temp) + "°"
                                        : I18n.t("set.placeHint")
                                    color: Weather.ready ? Colors.accent : Colors.fgDim
                                    opacity: Weather.ready ? 0.9 : 0.45
                                    elide: Text.ElideRight
                                    font.family: root.mono
                                    font.pixelSize: Fonts.captionSize
                                }
                            }

                            Field {
                                id: weatherInput
                                width: parent.width
                                height: 40
                                placeholder: I18n.t("set.placeInput")
                                mono: root.mono
                                text: Prefs.weatherPlace

                                onAccepted: (value) => {
                                    Prefs.set("weatherPlace", value.trim());
                                    Sfx.tapAlt();
                                }
                            }
                            SettingsAction {
                                width: parent.width
                                glyph: "󰄬"
                                label: I18n.t("settings.saveWeather")
                                onTriggered: {
                                    Prefs.set("weatherPlace", weatherInput.text.trim());
                                    Sfx.tapAlt();
                                }
                            }
                        }
                    }

                    SettingsSection {
                        visible: root.activeTab === "shell"
                        width: parent.width
                        glyph: "󰍹"
                        title: I18n.t("set.secMode")
                        SettingsToggle {
                            width: parent.width
                            title: I18n.t("set.minimal")
                            hint: I18n.t("settings.minimalRealHint")
                            checked: Prefs.minimalMode
                            onToggled: (value) => Prefs.set("minimalMode", value)
                        }
                    }
                    SettingsSection {
                        visible: root.activeTab === "health"
                        width: parent.width
                        glyph: "󰌌"
                        title: I18n.t("settings.healthTitle")
                        SettingsHealth { id: healthControl; width: parent.width }
                    }

                }
            }
        }
    }
}
