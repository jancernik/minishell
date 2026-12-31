pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.liquid
import qs.modules.web

// The web panels of one monitor, with a drawer for each edge that has any.
LiquidPanelGroup {
    id: root

    required property var modelData
    readonly property string monitorName: root.surface?.monitorName ?? ""

    surface: root.modelData
    open: WebPanels.current !== "" && WebPanels.monitor === root.monitorName
    onHideRequested: WebPanels.hide()

    Repeater {
        model: ScriptModel {
            values: [...new Set(WebPanels.panels.map(panel => panel.edge))]
        }

        WebDrawer {
            monitorName: root.monitorName
            barEdge: root.surface?.barEdge ?? 0
            carried: root.surface?.barMoving ?? false
        }
    }
}
