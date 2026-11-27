import QtQuick
import "root:/design"

QtObject {
    id: hold

    property bool active: false

    readonly property bool reduced: Motion.reducedMotion
    onReducedChanged: hold.sync()
    property bool held: false
    property bool slow: false

    onActiveChanged: hold.sync()

    function sync() {
        const wanted = hold.active && !hold.reduced;
        if (wanted === hold.held)
            return;
        hold.held = wanted;
        if (hold.slow)
            Phase.slowHolders += wanted ? 1 : -1;
        else
            Phase.holders += wanted ? 1 : -1;
    }

    Component.onCompleted: hold.sync()
    Component.onDestruction: {
        if (!hold.held)
            return;
        if (hold.slow)
            Phase.slowHolders -= 1;
        else
            Phase.holders -= 1;
    }
}
