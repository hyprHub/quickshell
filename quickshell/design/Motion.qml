pragma Singleton

import Quickshell
import QtQuick
import "root:/services"

Singleton {
    id: root
    readonly property bool reducedMotion: Prefs.reducedMotion
    function duration(ms) { return root.reducedMotion ? Math.min(ms, 80) : ms; }

    readonly property int instant: root.duration(Prefs.apple ? 100 : 90)
    readonly property int fast:    root.duration(Prefs.apple ? 150 : 130)
    readonly property int base:    root.duration(Prefs.apple ? 220 : 200)
    readonly property int slow:    root.duration(Prefs.apple ? 320 : 300)
    readonly property int lazy:    root.duration(Prefs.apple ? 520 : 560)

    readonly property var standard: [0.20, 0.00, 0.00, 1.00, 1, 1]
    readonly property var decel:    [0.05, 0.70, 0.10, 1.00, 1, 1]
    readonly property var accel:    [0.30, 0.00, 0.80, 0.15, 1, 1]
    readonly property var expo:     [0.16, 1.00, 0.30, 1.00, 1, 1]
    readonly property var glide:    [0.10, 0.90, 0.15, 1.00, 1, 1]
    readonly property var quick:    [0.40, 0.00, 0.90, 0.30, 1, 1]
    readonly property var snap:     [0.20, 1.00, 0.32, 1.00, 1, 1]
    readonly property var pop:      [0.18, 1.00, 0.32, 1.00, 1, 1]
    readonly property var elastic:  Prefs.apple ? [0.22, 1.00, 0.36, 1.00, 1, 1] : [0.18, 1.05, 0.32, 1.00, 1, 1]

    readonly property real tapSpring:  Prefs.apple ? 4.8 : 5.0
    readonly property real tapDamping: Prefs.apple ? 0.88 : 0.80
    readonly property real tapMass:    0.55

    readonly property real panelSpring:  Prefs.apple ? 3.6 : 3.2
    readonly property real panelDamping: Prefs.apple ? 0.90 : 0.84
    readonly property real panelMass:    0.9

    readonly property real heavySpring:  2.2
    readonly property real heavyDamping: 0.82
    readonly property real heavyMass:    1.4

    readonly property real isleOpenResponse:  Prefs.apple ? 0.4 : 0.46
    readonly property real isleOpenDamping:   Prefs.apple ? 0.92 : 0.88
    readonly property int  isleCloseMs:       root.duration(Prefs.apple ? 260 : 300)

    readonly property real isleWidthResponse: Prefs.apple ? 0.34 : 0.38
    readonly property real isleWidthDamping:  0.86

    readonly property real isleHoverResponse: 0.38
    readonly property real isleHoverDamping:  0.92
    readonly property real isleHoverScale:    1.028
    readonly property real islePeekResponse:  0.30
    readonly property real islePeekDamping:   0.86
    readonly property real islePeekScale:     1.04
    readonly property int  islePeekHoldMs:    root.duration(90)

    readonly property int  isleRevealDelay:   80
    readonly property int  isleRevealMs:      root.duration(280)
    readonly property int  isleHideMs:        root.duration(150)

    readonly property var  isleContent:       [0.22, 1.00, 0.36, 1.00, 1, 1]
    readonly property int  isleContentMs:     root.duration(340)

    readonly property real isleJelly:      0.052
    readonly property real isleJellyCap:   0.070
    readonly property real isleJellyCross: 0.62

    readonly property real isleTapScale:    0.965
    readonly property real isleTapResponse: 0.22
    readonly property real isleTapDamping:  0.86

    readonly property real isleSquashX:        0.055
    readonly property real isleSquashY:        0.17
    readonly property real isleSquashResponse: 0.26
    readonly property real isleSquashDamping:  0.78

    readonly property int  isleShakeMs:   root.duration(460)
    readonly property real isleShakePx:   9

    readonly property int  isleDozeSize:  12
    readonly property int  isleDozeMs:    3600

    readonly property int  isleGlossMs:    root.duration(760)
    readonly property real isleGlossAlpha: 0.16

    readonly property int  isleThrobMs:    root.duration(1100)
    readonly property real isleThrobScale: 1.022

    readonly property int  isleWindupMs:    root.duration(70)
    readonly property real isleWindupScale: 0.04

    readonly property int  isleCometLiftMs: root.duration(150)
    readonly property int  isleCometMs:     root.duration(640)

    readonly property real isleMagnetReach: 90
    readonly property real isleMagnetPull:  4

    readonly property int stagger: Prefs.reducedMotion ? 0 : 18

    function mix(a, b, t) { return a + (b - a) * t; }

    function delay(index) {
        return Math.min(index, 12) * root.stagger;
    }
}
