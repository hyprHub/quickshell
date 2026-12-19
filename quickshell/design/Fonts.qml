pragma Singleton
import Quickshell
import QtQuick
import "root:/services"

Singleton {
    id: root
    // All sources ship inside the release. No proprietary/system font is required.
    FontLoader { id: uiRegular; source: Quickshell.shellPath("assets/fonts/HyprHubSans-Regular.ttf") }
    FontLoader { id: uiMedium; source: Quickshell.shellPath("assets/fonts/HyprHubSans-Medium.ttf") }
    FontLoader { id: uiSemibold; source: Quickshell.shellPath("assets/fonts/HyprHubSans-SemiBold.ttf") }
    FontLoader { id: uiBold; source: Quickshell.shellPath("assets/fonts/HyprHubSans-Bold.ttf") }
    FontLoader { id: monoRegular; source: Quickshell.shellPath("assets/fonts/HyprHubMono-Regular.ttf") }
    FontLoader { id: monoMedium; source: Quickshell.shellPath("assets/fonts/HyprHubMono-Medium.ttf") }
    FontLoader { id: monoSemibold; source: Quickshell.shellPath("assets/fonts/HyprHubMono-SemiBold.ttf") }
    FontLoader { id: monoBold; source: Quickshell.shellPath("assets/fonts/HyprHubMono-Bold.ttf") }
    FontLoader { id: symbols; source: Quickshell.shellPath("assets/fonts/HyprHubSymbols-Regular.ttf") }
    readonly property bool ready: uiRegular.status === FontLoader.Ready
        && uiMedium.status === FontLoader.Ready && uiSemibold.status === FontLoader.Ready
        && uiBold.status === FontLoader.Ready && monoRegular.status === FontLoader.Ready
        && monoMedium.status === FontLoader.Ready && monoSemibold.status === FontLoader.Ready
        && monoBold.status === FontLoader.Ready && symbols.status === FontLoader.Ready
    readonly property string sans: uiRegular.name || "sans-serif"
    readonly property string mono: monoRegular.name || "monospace"
    readonly property string numeric: root.mono
    readonly property string glyph: symbols.name || root.sans
    readonly property string display: Prefs.fontDisplay === "HyprHub Mono" ? root.mono : root.sans
    readonly property var displayChoices: [
        { value: "HyprHub Sans", label: "Inter UI" },
        { value: "HyprHub Mono", label: "JetBrains Mono" }
    ]
    readonly property int regular: Font.Normal
    readonly property int medium: Font.Medium
    readonly property int semibold: Font.DemiBold
    readonly property int bold: Font.Bold
    readonly property real captionSize: Scaler.f(11)
    readonly property real smallSize: root.captionSize
    readonly property real bodySize: Scaler.f(13)
    readonly property real headingSize: Scaler.f(14)
    readonly property real sectionSize: Scaler.f(16)
    readonly property real titleSize: Scaler.f(18)
    readonly property real displaySize: Scaler.f(28)
}
