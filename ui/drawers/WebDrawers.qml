pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.liquid
import qs.services

// The web panels of one monitor, with a drawer for each edge that has any.
LiquidShapeGroup {
    id: root

    required property string monitorName
    required property real barEdge
    required property bool barMoving
    readonly property bool open: WebPanels.current !== "" && WebPanels.monitor === root.monitorName
    readonly property var drawers: root.children.filter(child => child.isLiquidContainer === true)
    // Open, or still closing.
    readonly property bool presented: root.drawers.some(drawer => drawer.presented)

    function covers(position: point): bool {
        return root.drawers.some(drawer => drawer.presented && drawer.covers(position));
    }

    Repeater {
        model: ScriptModel {
            values: [...new Set(WebPanels.panels.map(panel => panel.edge))]
        }

        WebDrawer {
            monitorName: root.monitorName
            barEdge: root.barEdge
            carried: root.barMoving
        }
    }
}
