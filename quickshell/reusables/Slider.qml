import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Rectangle {
    id: control

    property real value: 0
    property real step: 0.05
    property color tint: Colors.accent
    property bool silent: false

    signal moved(real value)
    signal released()

    readonly property bool dragging: area.pressed
    property real draggedValue: 0
    readonly property real displayedValue: dragging ? draggedValue : value

    height: 6
    radius: height / 2
    color: Prefs.apple ? Colors.alpha(Colors.fg, 0.16)
                       : Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.2)

    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, control.displayedValue))
        height: parent.height
        radius: parent.radius
        color: control.tint

        Behavior on width {
            enabled: !Motion.reducedMotion && (!control.dragging)
            NumberAnimation { duration: Motion.fast }
        }
    }

    Rectangle {
        id: knob

        width: Prefs.apple ? 20 : 14
        height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: parent.width * Math.max(0, Math.min(1, control.displayedValue)) - width / 2
        color: Prefs.apple ? "white" : control.tint
        opacity: Prefs.apple || hover.hovered || control.dragging ? 1 : 0

        RectangularShadow {
            z: -1
            anchors.fill: parent
            visible: Prefs.apple
            radius: parent.radius
            blur: 6
            offset.y: 2
            color: Qt.rgba(0, 0, 0, 0.4)
        }
        scale: control.dragging ? 1.15 : 1

        Behavior on opacity { enabled: !Motion.reducedMotion; NumberAnimation { duration: Motion.fast } }
        Behavior on scale { enabled: !Motion.reducedMotion; Spring {} }
        Behavior on x {
            enabled: !Motion.reducedMotion && (!control.dragging)
            NumberAnimation { duration: Motion.fast }
        }
    }

    HoverHandler { id: hover }

    MouseArea {
        id: area

        anchors.fill: parent
        anchors.margins: -10

        function apply(mouse) {
            const raw = Math.max(0, Math.min(1, area.mapToItem(control, mouse.x, mouse.y).x / Math.max(1, control.width)));
            const step = Math.max(0.001, control.step);
            const snapped = Math.max(0, Math.min(1, Math.round(raw / step) * step));
            if (Math.abs(snapped - control.draggedValue) < step / 2)
                return;
            control.draggedValue = snapped;
            if (!control.silent)
                Sfx.tick();
            control.moved(snapped);
        }

        onPressed: (mouse) => {
            control.draggedValue = control.value;
            area.apply(mouse);
        }
        onPositionChanged: (mouse) => {
            if (area.pressed)
                area.apply(mouse);
        }
        onReleased: {
            if (!control.silent)
                Sfx.tap();
            control.released();
        }
    }
}
