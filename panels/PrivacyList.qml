import QtQuick
import "root:/design"
import "root:/services"
import "root:/reusables"
Column {
    id: root
    spacing: 8
    Repeater {
        model: [{kind:"mic",icon:"mic"},{kind:"camera",icon:"camera"},{kind:"location",icon:"map-pin"}]
        delegate: Rectangle {
            id: sensor
            required property var modelData
            readonly property var apps: Privacy.entries.filter(x => x.kind === modelData.kind)
            readonly property bool active: apps.length > 0
            readonly property string state: Privacy.status[modelData.kind] || "unavailable"
            readonly property color ink: modelData.kind === "mic" ? Colors.warn : modelData.kind === "camera" ? Colors.good : Colors.accent
            width: root.width
            height: details.implicitHeight + 22
            radius: 16
            color: Colors.alpha(active ? sensor.ink : Colors.fg, active ? 0.10 : 0.045)
            OutlineIcon { x:12; y:13; width:18; height:18; name:sensor.modelData.icon; tint:sensor.active ? sensor.ink : Colors.fgDim }
            Column {
                id: details
                x:40; y:11; width:parent.width-52; spacing:5
                Text {
                    text: I18n.t("privacy."+sensor.modelData.kind)
                    color:Colors.fg; font.family:Fonts.display; font.pixelSize:Fonts.bodySize; font.weight:Font.DemiBold
                }
                Repeater {
                    model: sensor.apps
                    delegate: Text {
                        required property var modelData
                        width: details.width
                        text: modelData.app + (modelData.pid ? " · " + modelData.pid : "")
                        textFormat:Text.PlainText; elide:Text.ElideRight
                        color:Colors.fg; font.family:Fonts.display; font.pixelSize:Fonts.captionSize
                    }
                }
                Text {
                    width:parent.width; wrapMode:Text.WordWrap
                    text: sensor.state === "checking" ? I18n.t("privacy.checking")
                        : Privacy.stale ? I18n.t("privacy.stale")
                        : sensor.active ? (sensor.apps.some(x => x.source === "v4l2-open") ? I18n.t("privacy.deviceOpen") : I18n.t("privacy.active"))
                        : sensor.state === "not-running" ? I18n.t("privacy.notRunning")
                        : sensor.state === "ok" ? I18n.t("privacy.idle") : I18n.t("privacy.unknown")
                    color: sensor.active ? sensor.ink : Colors.fgDim
                    font.family:Fonts.display; font.pixelSize:Fonts.captionSize
                }
            }
        }
    }
}
