pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property int morph: Prefs.apple ? 320 : 650

    readonly property bool apple: Prefs.apple

    property color srcBg:           "#0c0f16"
    property color srcBgAlt:        "#181c27"
    property color srcFg:           "#d7dcf5"
    property color srcFgDim:        "#aab2cf"
    property color srcOutline:      "#69728a"
    property color srcOutlineFaint: "#1d2230"
    property color srcAccent:       "#91b9f8"
    property color srcAccentAlt:    "#c2aaed"
    property color srcAccentText:   "#11111b"
    property color srcBad:          "#ed91aa"

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.cache/matugen/colors.json"
        watchChanges: true

        onFileChanged: reload()
        onLoaded: {
            let p;
            try {
                p = JSON.parse(file.text());
            } catch (e) {
                return;
            }

            if (p.bg)           root.srcBg = p.bg;
            if (p.bgAlt)        root.srcBgAlt = p.bgAlt;
            if (p.fg)           root.srcFg = p.fg;
            if (p.fgDim)        root.srcFgDim = p.fgDim;
            if (p.outline)      root.srcOutline = p.outline;
            if (p.outlineFaint) root.srcOutlineFaint = p.outlineFaint;
            if (p.accent)       root.srcAccent = p.accent;
            if (p.accentAlt)    root.srcAccentAlt = p.accentAlt;
            if (p.accentText)   root.srcAccentText = p.accentText;
            if (p.bad)          root.srcBad = p.bad;
        }
    }

    property color bg: root.apple ? "#000000" : srcBg
    Behavior on bg { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    property color bgAlt: root.apple ? "#2c2c2e" : srcBgAlt
    Behavior on bgAlt { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    property color fg: root.apple ? "#f5f5f7" : srcFg
    Behavior on fg { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    property color fgDim: root.apple ? "#98989f" : srcFgDim
    Behavior on fgDim { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    property color outline: root.apple ? "#636366" : srcOutline
    Behavior on outline { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    property color outlineFaint: root.apple ? "#242426" : srcOutlineFaint
    Behavior on outlineFaint { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    // Restrained wallpaper-derived accent; neutral enough for daily use.
    property color accent: root.apple ? "#0a84ff" : root.step(srcAccent, root.fg, 0.37)
    Behavior on accent {
        enabled: !Motion.reducedMotion; SequentialAnimation {
            PauseAnimation { duration: Motion.duration(90) }
            ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic }
        }
    }

    property color accentAlt: root.apple ? "#bf5af2" : root.step(srcAccentAlt, root.fg, 0.43)
    Behavior on accentAlt {
        enabled: !Motion.reducedMotion; SequentialAnimation {
            PauseAnimation { duration: Motion.duration(140) }
            ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic }
        }
    }

    property color accentText: root.apple ? "#ffffff" : srcAccentText
    Behavior on accentText { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    property color bad: root.apple ? "#ff453a" : root.step(srcBad, root.fg, 0.22)
    Behavior on bad { enabled: !Motion.reducedMotion; ColorAnimation { duration: root.morph; easing.type: Easing.InOutCubic } }

    // Composite translucent fills before measuring foreground contrast.
    function luminance(c) {
        function linear(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b);
    }
    function onFill(fill, backdrop) {
        const base = backdrop === undefined ? root.surface1 : backdrop;
        const opaque = root.mix(base, fill, fill.a);
        const light = (1.05) / (root.luminance(opaque) + 0.05);
        const dark = (root.luminance(opaque) + 0.05) / 0.05;
        return light >= dark ? Qt.rgba(1, 1, 1, 1) : Qt.rgba(0, 0, 0, 1);
    }

    function step(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t,
                       1);
    }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t,
                       a.a + (b.a - a.a) * t);
    }

    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    readonly property color surface1: root.apple ? "#1c1c1e" : root.step(root.bg, root.bgAlt, 0.34)
    readonly property color surface2: root.apple ? "#2c2c2e" : root.step(root.bg, root.bgAlt, 0.67)
    readonly property color surface3: root.apple ? "#3a3a3c" : root.bgAlt

    function surfaceFor(level) {
        switch (Math.max(0, Math.min(3, level))) {
        case 1:  return root.surface1;
        case 2:  return root.surface2;
        case 3:  return root.surface3;
        default: return root.bg;
        }
    }

    readonly property real statusSat:
        Math.max(0.42, Math.min(0.76, bad.hslSaturation))
    readonly property real statusLight:
        Math.max(0.55, Math.min(0.80, bad.hslLightness))

    readonly property color warn: root.apple ? "#ff9f0a" : Qt.hsla(0.11, statusSat, statusLight, 1)
    readonly property color good: root.apple ? "#30d158" : Qt.hsla(0.36, statusSat, statusLight, 1)

    readonly property color selection:
        Qt.hsla(Math.max(0, root.accent.hslHue),
                Math.min(0.72, Math.max(0.5, root.accent.hslSaturation)),
                0.52, 1)

    readonly property color accentWash: root.step(root.bg, root.accent, 0.10)
    readonly property color accentSoft: root.step(root.bg, root.accent, 0.22)
    readonly property color accentDim:  root.step(root.bg, root.accent, 0.48)

    readonly property color accentGlow:
        Qt.hsla(root.accent.hslHue,
                Math.min(1.0, root.accent.hslSaturation * 1.15),
                Math.max(0.62, root.accent.hslLightness),
                1)

    readonly property color shadowTone:
        Qt.hsla(root.bg.hslHue,
                Math.min(0.55, root.bg.hslSaturation * 1.4),
                0.035,
                1)

    function shadow(a) {
        return root.alpha(root.shadowTone, a);
    }

    readonly property color lightTone: root.step("#ffffff", root.accentGlow, 0.22)

    function light(a) {
        return root.alpha(root.lightTone, a);
    }
}
