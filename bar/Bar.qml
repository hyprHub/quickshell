import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property var panels: ({})
    // A Wayland layer-shell surface must be recreated when its edge changes.
    // We keep two Bar scopes with fixed anchors, but instantiate windows only
    // for the active edge (via Variants). Never reuse a top window as bottom.
    property bool bottom: false

    Variants {
        model: (Prefs.barAtTop !== root.bottom) ? Quickshell.screens : []

        PanelWindow {
            WlrLayershell.namespace: "qs-bar"
            id: win
            required property var modelData
            screen: modelData

            readonly property string screenName: modelData.name

            anchors {
                top: !root.bottom
                bottom: root.bottom
                left: true
                right: true
            }

            implicitHeight: 96
            exclusiveZone: win.autohide ? 0 : BarConfig.s("barHeight", win.screenName)
            color: "transparent"

            mask: Region { item: hitbox }

            readonly property bool autohide: BarConfig.s("autohide", win.screenName)

            property bool peeking: false
            property bool held: true
            readonly property bool revealed: !win.autohide || win.held

            function settle() {
                hideTimer.stop();
                if (win.autohide && !win.peeking)
                    hideTimer.restart();
                else
                    win.held = true;
            }

            onAutohideChanged: win.settle()
            Component.onCompleted: win.settle()

            onPeekingChanged: {
                if (win.peeking) {
                    hideTimer.stop();
                    win.held = true;
                } else if (win.autohide) {
                    hideTimer.restart();
                }
            }

            Timer {
                id: hideTimer
                interval: BarConfig.s("autohideDelay", win.screenName)
                onTriggered: if (win.autohide && !win.peeking) win.held = false;
            }

            Item {
                id: hitbox
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: !root.bottom ? parent.top : undefined
                anchors.bottom: !root.bottom ? undefined : parent.bottom
                height: win.revealed ? BarConfig.s("barHeight", win.screenName)
                                     : BarConfig.s("autohidePeek", win.screenName)
                z: 300

                HoverHandler {
                    onHoveredChanged: win.peeking = hovered
                }
            }

            readonly property bool yielded:
                IslandConfig.s("enabled") && IslandConfig.s("inBar")
                && IslandConfig.s("barTakeover")

            readonly property string barStyle: BarConfig.s("barStyle", win.screenName)
            readonly property bool solidZones: barStyle === "solid"
            readonly property bool monoline: !Prefs.apple && barStyle === "bar"
            readonly property bool pills: Prefs.apple || BarConfig.s("distinctPills", win.screenName)

            component Island: Item {
                id: island

                property bool hovered: false
                property int introDelay: 0

                property Blobs blobField: null
                readonly property bool blobbed:
                    island.blobField !== null && BarConfig.s("blob", win.screenName)
                    && !win.monoline && !Prefs.apple

                readonly property bool isBlob: true
                readonly property real blobOffsetY: intro.y

                function blobSync() {
                    if (island.blobField)
                        island.blobField.requestSync();
                }

                onXChanged: island.blobSync()
                onYChanged: island.blobSync()
                onWidthChanged: island.blobSync()
                onHeightChanged: island.blobSync()
                onScaleChanged: island.blobSync()
                onVisibleChanged: island.blobSync()
                onBlobOffsetYChanged: island.blobSync()
                Component.onDestruction: island.blobSync()

                property real radius: Prefs.apple ? height / 2 : BarConfig.s("radius", win.screenName)
                property color color: Prefs.apple
                    ? (hovered ? Appearance.pillHover : Appearance.pillFill)
                    : Colors.alpha(Colors.bg,
                        (hovered ? BarConfig.s("fillHover", win.screenName) : BarConfig.s("fill", win.screenName)) / 100)
                property color borderColor: Prefs.apple
                    ? (hovered ? Appearance.panelEdge : Appearance.pillEdge)
                    : (hovered ? Colors.alpha(Colors.accent, 0.80)
                               : Colors.alpha(Colors.outline, BarConfig.s("borderAlpha", win.screenName) / 100))

                default property alias content: body.data

                scale: hovered && (Prefs.apple || BarConfig.s("hoverGrow", win.screenName))
                      ? (Prefs.apple ? 1.035 : island.blobbed ? 1.07 : 1.04) : 1.0

                Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.base } }
                Behavior on borderColor { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.base } }
                Behavior on scale {
                    enabled: !Motion.reducedMotion; SpringAnimation {
                        spring: Motion.tapSpring
                        damping: Motion.tapDamping
                        mass: Motion.tapMass
                        epsilon: 0.001
                    }
                }

                Rectangle {
                    id: plate
                    anchors.fill: parent
                    visible: win.monoline ? win.pills
                                          : (!island.blobbed || win.pills)
                    radius: island.radius
                    color: island.color
                    antialiasing: true
                    border.width: Prefs.apple ? 1 : (BarConfig.s("border", win.screenName) ? 2 : 0)
                    border.color: island.borderColor

                    layer.enabled: BarConfig.s("shadow", win.screenName)
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Prefs.apple ? Qt.rgba(0, 0, 0, island.hovered ? 0.7 : 0.46)
                                                   : Colors.shadow(island.hovered ? 0.45 : 0.30)
                        shadowBlur: Prefs.apple ? 0.80 : 0.60
                        shadowVerticalOffset: Prefs.apple ? 5 : 3
                    }

                    Sheen {
                        anchors.fill: parent
                        radius: island.radius
                        border: false
                        grain: false
                        strength: 0.65
                    }
                }

                Item {
                    id: body
                    anchors.fill: parent
                    readonly property real radius: island.radius
                }

                HoverHandler {
                    onHoveredChanged: {
                        island.hovered = hovered;
                        if (!island.blobField)
                            return;
                        if (hovered)
                            island.blobField.hoverItem = island;
                        else if (island.blobField.hoverItem === island)
                            island.blobField.hoverItem = null;
                    }
                }

                readonly property bool intros:
                    BarConfig.s("intro", win.screenName) && !BarConfig.introPlayed

                opacity: island.intros ? 0 : 1
                transform: Translate { id: intro; y: island.intros ? -42 : 0 }

                Component.onCompleted: {
                    island.blobSync();
                    if (island.intros)
                        introAnim.start();
                }

                SequentialAnimation {
                    id: introAnim

                    PauseAnimation { duration: island.introDelay }

                    ParallelAnimation {
                        NumberAnimation {
                            target: intro; property: "y"; to: 0
                            duration: Motion.duration(620)
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.snap
                        }
                        NumberAnimation {
                            target: island; property: "opacity"; to: 1
                            duration: Motion.duration(380)
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            component ConfiguredIsland: Island {
                id: tile

                required property var isle
                required property int position

                property bool wantsRing: false

                // Every bar island enters on the same beat as the centre
                // clock island.  Position-based staggering made the left and
                // right controls feel like different animation systems.
                introDelay: Motion.base
                height: BarConfig.s("islandHeight", win.screenName)
                width: modRow.implicitWidth + BarConfig.s("islandPadding", win.screenName) * 2

                property int shownCount: 0
                visible: shownCount > 0

                function recount() {
                    let n = 0;
                    for (let i = 0; i < modRow.children.length; i++) {
                        const slot = modRow.children[i];
                        if (slot && slot.item && slot.item.shown)
                            n++;
                    }
                    tile.shownCount = n;
                }

                RectRing {
                    id: secondsArc
                    anchors.fill: parent
                    radius: parent.radius
                    visible: tile.wantsRing && (!win.monoline || win.pills)
                    thickness: clockFeedback ? 2.5 : 2
                    inset: 1

                    readonly property bool clockFeedback:
                        !IslandConfig.s("inBar") && Prefs.osdStyle === "island" && Feedback.shown

                    color: clockFeedback
                        ? Colors.accent
                        : Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.85)

                    property real sweep: 0

                    Timer {
                        interval: 160
                        running: secondsArc.visible && !secondsArc.clockFeedback
                        repeat: true
                        triggeredOnStart: true
                        onTriggered: {
                            const d = new Date();
                            secondsArc.sweep =
                                (d.getSeconds() + d.getMilliseconds() / 1000) / 60;
                        }
                    }

                    value: clockFeedback
                        ? Math.max(0, Math.min(1, Feedback.value))
                        : sweep

                    wave: clockFeedback
                    amplitude: clockFeedback
                        ? 0.4 + Math.max(0, Math.min(1, Feedback.value)) * 1.9
                        : 0
                    wavelength: 34

                    Behavior on amplitude {
                        enabled: !Motion.reducedMotion; NumberAnimation {
                            duration: Motion.base
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.decel
                        }
                    }

                    NumberAnimation on phase {
                        running: secondsArc.visible && secondsArc.clockFeedback
                        loops: Motion.reducedMotion ? 1 : Animation.Infinite
                        from: 0
                        to: Math.PI * 2
                        duration: Motion.duration(1400)
                    }

                    Behavior on thickness { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.base } }
                    Behavior on value {
                        enabled: !Motion.reducedMotion && (secondsArc.clockFeedback)
                        NumberAnimation {
                            duration: Motion.slow
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.expo
                        }
                    }
                }

                SequentialAnimation {
                    id: nudge
                    NumberAnimation {
                        target: tile; property: "scale"
                        to: 1.06; duration: Motion.instant
                    }
                    NumberAnimation {
                        target: tile; property: "scale"
                        to: 1.0; duration: Motion.slow
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Motion.snap
                    }
                }

                Connections {
                    target: Feedback
                    enabled: tile.wantsRing
                    function onPulseChanged() {
                        if (!IslandConfig.s("inBar") && Prefs.osdStyle === "island" && Feedback.shown)
                            nudge.restart();
                    }
                }

                Row {
                    id: modRow
                    anchors.centerIn: parent
                    height: parent.height
                    spacing: BarConfig.s("itemSpacing", win.screenName)

                    Repeater {
                        model: tile.isle.items

                        Loader {
                            id: slot
                            required property var modelData
                            anchors.verticalCenter: parent.verticalCenter
                            sourceComponent: modules.component(modelData.type)

                            visible: item ? item.shown : false

                            Connections {
                                target: slot.item
                                function onShownChanged() { tile.recount(); }
                            }

                            onLoaded: {
                                item.item = modelData;
                                if (modelData.type === "clock"
                                    && BarConfig.opt(modelData, "seconds"))
                                    tile.wantsRing = true;
                                tile.recount();
                            }
                        }
                    }
                }
            }

            Timer {
                interval: 1200
                running: !BarConfig.introPlayed
                onTriggered: BarConfig.introPlayed = true
            }

            Modules {
                id: modules
                screenName: win.screenName
                tipHost: tips
                panels: root.panels
            }

            component ZoneBlobs: Blobs {
                z: -1
                visible: !Prefs.apple && BarConfig.s("blob", win.screenName) && count > 0 && !win.monoline

                fuse: win.solidZones
                    ? BarConfig.s("islandGap", win.screenName) * 0.9 + 4
                    : BarConfig.s("blobFuse", win.screenName)
                corner: Prefs.apple ? BarConfig.s("islandHeight", win.screenName) / 2
                                    : BarConfig.s("radius", win.screenName)

                fillColor: Colors.bg
                fillAlpha: BarConfig.s("fill", win.screenName) / 100
                hoverColor: Colors.bg
                hoverAlpha: BarConfig.s("fillHover", win.screenName) / 100
                strokeColor: Colors.outline
                strokeAlpha: BarConfig.s("border", win.screenName)
                    ? BarConfig.s("borderAlpha", win.screenName) / 100 : 0
                stroke: BarConfig.s("border", win.screenName) ? 1.5 : 0

                shadow: BarConfig.s("shadow", win.screenName)
            }

            component GlideTransition: Transition {
                enabled: BarConfig.s("blob", win.screenName) && BarConfig.s("blobGlide", win.screenName)
                NumberAnimation {
                    properties: "x"
                    duration: Motion.slow
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Motion.glide
                }
            }

            Item {
                id: strip
                anchors.top: !root.bottom ? parent.top : undefined
                anchors.bottom: !root.bottom ? undefined : parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: BarConfig.s("barHeight", win.screenName)

                transform: Translate {
                    y: win.revealed
                        ? 0
                        : (!root.bottom ? -strip.height - 6
                                          : strip.height + 6)

                    Behavior on y {
                        enabled: !Motion.reducedMotion; NumberAnimation {
                            duration: Motion.slow
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.expo
                        }
                    }
                }

                Rectangle {
                    id: mono
                    z: -2
                    visible: win.monoline && !win.yielded

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * BarConfig.s("monoWidth", win.screenName) / 100
                    height: Math.max(1, parent.height
                                        - BarConfig.s("monoInset", win.screenName) * 2)

                    radius: BarConfig.s("monoRadius", win.screenName)
                    antialiasing: radius > 0
                    color: Colors.alpha(Colors.bg, BarConfig.s("monoFill", win.screenName) / 100)
                    border.width: BarConfig.s("monoBorder", win.screenName) ? 1 : 0
                    border.color: Colors.alpha(Colors.outline,
                                               BarConfig.s("borderAlpha", win.screenName) / 100)

                    Behavior on color { enabled: !Motion.reducedMotion; ColorAnimation { duration: Motion.base } }
                    Behavior on width {
                        enabled: !Motion.reducedMotion; NumberAnimation {
                            duration: Motion.slow
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.glide
                        }
                    }

                    Sheen {
                        anchors.fill: parent
                        radius: mono.radius
                        border: false
                        grain: false
                        strength: 0.65
                    }

                    Rectangle {
                        visible: BarConfig.s("monoRule", win.screenName)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: !root.bottom ? undefined : parent.top
                        anchors.bottom: !root.bottom ? parent.bottom : undefined
                        height: 1
                        color: Colors.alpha(Colors.outline,
                                            BarConfig.s("borderAlpha", win.screenName) / 100)
                    }
                }

                Rectangle {
                    z: -3
                    visible: win.monoline && !win.yielded
                             && BarConfig.s("shadow", win.screenName)
                    anchors.left: mono.left
                    anchors.right: mono.right
                    anchors.top: !root.bottom ? mono.bottom : undefined
                    anchors.bottom: !root.bottom ? undefined : mono.top
                    height: 10
                    radius: mono.radius > 0 ? mono.radius : 0

                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop {
                            position: 0
                            color: !root.bottom ? Colors.shadow(0.28)
                                                  : "transparent"
                        }
                        GradientStop {
                            position: 1
                            color: !root.bottom ? "transparent"
                                                  : Colors.shadow(0.28)
                        }
                    }
                }

                Item {
                    id: dotsChip
                    z: 5
                    readonly property bool wanted: DotsUpdate.available
                    readonly property real gap: BarConfig.s("islandGap", win.screenName)
                    readonly property real margin: BarConfig.s("edgeMargin", win.screenName)
                    readonly property real full: chipRow.implicitWidth + 26

                    height: BarConfig.s("islandHeight", win.screenName)
                    width: dotsChip.wanted ? dotsChip.full : dotsChip.height
                    anchors.verticalCenter: parent.verticalCenter
                    x: win.yielded || leftZone.width <= 0
                        ? dotsChip.margin
                        : field.x + leftZone.x + leftZone.width + dotsChip.gap
                    visible: opacity > 0.01
                    opacity: dotsChip.wanted ? 1 : 0
                    scale: dotsChip.wanted ? (chipMouse.containsMouse ? 1.05 : 1) : 0.6

                    Behavior on x { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.slow; easing.type: Easing.Bezier; easing.bezierCurve: Motion.glide } }
                    Behavior on width { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.duration(620); easing.type: Easing.OutCubic } }
                    Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.duration(420); easing.type: Easing.OutCubic } }
                    Behavior on scale { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.duration(420); easing.type: Easing.OutCubic } }

                    Rectangle {
                        id: chipPlate
                        anchors.fill: parent
                        radius: Math.min(height / 2, BarConfig.s("radius", win.screenName))
                        color: Colors.alpha(Colors.bg, (chipMouse.containsMouse
                            ? BarConfig.s("fillHover", win.screenName)
                            : BarConfig.s("fill", win.screenName)) / 100)
                        border.width: 1
                        border.color: Colors.alpha(Colors.accent, chipPlate.glow)
                        antialiasing: true
                        clip: true

                        property real glow: 0.3
                        SequentialAnimation on glow {
                            running: dotsChip.wanted
                            loops: Motion.reducedMotion ? 1 : Animation.Infinite
                            NumberAnimation { from: 0.25; to: 0.75; duration: Motion.duration(2800); easing.type: Easing.InOutSine }
                            NumberAnimation { from: 0.75; to: 0.25; duration: Motion.duration(2800); easing.type: Easing.InOutSine }
                        }

                        Rectangle {
                            id: chipSheen
                            width: parent.height * 1.6
                            height: parent.height * 3
                            anchors.verticalCenter: parent.verticalCenter
                            rotation: 22
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.5; color: Colors.alpha(Colors.accent, 0.22) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                            SequentialAnimation on x {
                                running: dotsChip.wanted
                                loops: Motion.reducedMotion ? 1 : Animation.Infinite
                                PauseAnimation { duration: Motion.duration(2400) }
                                NumberAnimation {
                                    from: -chipSheen.width * 1.5; to: dotsChip.full + chipSheen.width
                                    duration: Motion.duration(1800); easing.type: Easing.InOutCubic
                                }
                                PauseAnimation { duration: Motion.duration(3800) }
                            }
                        }

                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 7
                            opacity: dotsChip.width > dotsChip.full * 0.8 ? 1 : 0
                            Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.duration(300) } }

                            Text {
                                id: chipGlyph
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰚰"
                                color: Colors.accent
                                font.family: Fonts.glyph
                                font.pixelSize: Fonts.headingSize
                                SequentialAnimation on rotation {
                                    running: dotsChip.wanted
                                    loops: Motion.reducedMotion ? 1 : Animation.Infinite
                                    PauseAnimation { duration: Motion.duration(3200) }
                                    NumberAnimation { from: 0; to: 360; duration: Motion.duration(1400); easing.type: Easing.InOutCubic }
                                    PauseAnimation { duration: Motion.duration(2400) }
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.t("dots.update")
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.bodySize
                                font.weight: Font.DemiBold
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: DotsUpdate.size()
                                color: Colors.alpha(Colors.fgDim, 0.7)
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.captionSize
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: dotsChip.wanted
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Sfx.tick();
                            DotsUpdate.open();
                        }
                    }
                }

                Item {
                    id: field
                    visible: !win.yielded
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.monoline ? mono.width : parent.width
                    height: parent.height

                    Row {
                        id: leftZone
                        anchors.left: parent.left
                        anchors.leftMargin: BarConfig.s("edgeMargin", win.screenName)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: BarConfig.s("islandGap", win.screenName)

                        move: GlideTransition {}
                        add: GlideTransition {}

                        Repeater {
                            model: BarConfig.islands("left", win.screenName)

                            ConfiguredIsland {
                                required property var modelData
                                required property int index
                                isle: modelData
                                position: index
                                blobField: leftBlob
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    ZoneBlobs {
                        id: leftBlob
                        host: leftZone
                    }

                    Row {
                        id: centerZone
                        // The actual middle clock is the animated Island overlay.
                        visible: !(IslandConfig.s("enabled") && IslandConfig.s("inBar"))
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: BarConfig.s("islandGap", win.screenName)

                        move: GlideTransition {}
                        add: GlideTransition {}

                        Repeater {
                            model: BarConfig.islands("center", win.screenName)

                            ConfiguredIsland {
                                required property var modelData
                                required property int index
                                isle: modelData
                                position: index + 2
                                blobField: centerBlob
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    ZoneBlobs {
                        id: centerBlob
                        host: centerZone
                        visible: centerZone.visible && BarConfig.s("blob", win.screenName)
                    }

                    Row {
                        id: rightZone
                        anchors.right: parent.right
                        anchors.rightMargin: BarConfig.s("edgeMargin", win.screenName)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: BarConfig.s("islandGap", win.screenName)

                        move: GlideTransition {}
                        add: GlideTransition {}

                        Repeater {
                            model: BarConfig.islands("right", win.screenName)

                            ConfiguredIsland {
                                required property var modelData
                                required property int index
                                isle: modelData
                                position: index + 3
                                blobField: rightBlob
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }

                    ZoneBlobs {
                        id: rightBlob
                        host: rightZone
                    }
                }
            }

            IdleInhibitor {
                window: win
                enabled: {
                    const list = ToplevelManager.toplevels
                        ? ToplevelManager.toplevels.values : [];
                    for (const t of list) {
                        if (t && t.fullscreen) return true;
                    }
                    return false;
                }
            }

            Item {
                id: tips
                anchors.fill: parent
                z: 200

                property Item current: null
                property string text: ""

                function show(item, str) {
                    if (!str || str === "") return;
                    tips.current = item;
                    tips.text = str;
                }

                function hide(item) {
                    if (tips.current === item) {
                        tips.current = null;
                        tips.text = "";
                    }
                }

                readonly property point at: current
                    ? current.mapToItem(tips, current.width / 2,
                                        !root.bottom ? current.height : 0)
                    : Qt.point(0, 0)

                Rectangle {
                    id: bubble
                    visible: opacity > 0.01
                    opacity: tips.current ? 1 : 0
                    Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }

                    x: Math.max(6, Math.min(tips.width - width - 6,
                                            tips.at.x - width / 2))
                    y: !root.bottom ? 42 : tips.height - height - 42
                    Behavior on x { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.duration(120); easing.type: Easing.OutCubic } }

                    width: tipText.implicitWidth + 20
                    height: tipText.implicitHeight + 14
                    radius: Shape.chip
                    color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.96)
                    border.width: 1
                    border.color: Qt.rgba(Colors.outline.r, Colors.outline.g,
                                          Colors.outline.b, 0.35)

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Qt.rgba(0, 0, 0, 0.40)
                        shadowBlur: 0.6
                        shadowVerticalOffset: 3
                    }

                    Text {
                        id: tipText
                        anchors.centerIn: parent
                        text: tips.text
                        color: Colors.fgDim
                        horizontalAlignment: Text.AlignHCenter
                        font.family: Fonts.mono
                        font.pixelSize: Fonts.captionSize
                        lineHeight: 1.25
                    }
                }
            }
        }
    }
}
