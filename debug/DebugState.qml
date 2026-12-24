pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.liquid
import qs.services

// Lab parameters from the debug.* settings, which the debug panel edits, and
// the panel's own session state.
Singleton {
    id: root

    readonly property string drawerEdge: Config.stringValue("debug.liquidDrawerEdge", "right")
    readonly property string drawerAlignment: Config.stringValue("debug.liquidDrawerAlignment", "end")
    readonly property string modalEdge: Config.stringValue("debug.liquidModalEdge", "right")
    readonly property string modalAlignment: Config.stringValue("debug.liquidModalAlignment", "start")
    readonly property bool modalDismiss: Config.boolValue("debug.liquidModalDismiss", true)
    readonly property bool cardVisible: Config.boolValue("debug.liquidCard", false)
    readonly property string cardPosition: Config.stringValue("debug.liquidCardPosition", "bottom-center")
    readonly property bool stressVisible: Config.boolValue("debug.liquidStress", false)
    readonly property int stressCount: Config.intValue("debug.liquidStressCount", 8)

    property bool panelVisible: true
    property bool panelCollapsed: false
    property string panelMonitor: ""
    // Monitor that hosts the panel; the panel's controls act on this monitor.
    readonly property string monitor: {
        const names = Quickshell.screens.map(screen => screen.name);
        return names.indexOf(root.panelMonitor) >= 0 ? root.panelMonitor : names[0] ?? "";
    }

    Component.onCompleted: root.panelMonitor = Hyprland.focusedMonitor?.name ?? ""

    function edge(name: string): int {
        if (name === "top")
            return LiquidDrawer.Edge.Top;
        if (name === "bottom")
            return LiquidDrawer.Edge.Bottom;
        if (name === "left")
            return LiquidDrawer.Edge.Left;
        return LiquidDrawer.Edge.Right;
    }

    function alignment(name: string, horizontalEdge: bool): int {
        if (name === "center")
            return horizontalEdge ? Qt.AlignHCenter : Qt.AlignVCenter;
        if (name === "end")
            return horizontalEdge ? Qt.AlignRight : Qt.AlignBottom;
        return horizontalEdge ? Qt.AlignLeft : Qt.AlignTop;
    }
}
