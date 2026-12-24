pragma ComponentBehavior: Bound

import QtQuick
import qs.debug
import qs.liquid
import qs.theme

// A standalone drawer, placed by the edge and alignment in the debug panel.
LiquidDrawer {
    id: root

    readonly property string edgeName: DebugState.drawerEdge.toUpperCase()
    readonly property string alignmentName: DebugState.drawerAlignment.toUpperCase()
    readonly property bool horizontalEdge: edge === LiquidDrawer.Edge.Top || edge === LiquidDrawer.Edge.Bottom
    readonly property real topBoundaryY: Theme.barSolid ? Theme.barHeight : 0

    presentationId: "debug-liquid-drawer"
    edge: DebugState.edge(DebugState.drawerEdge)
    alignment: DebugState.alignment(DebugState.drawerAlignment, horizontalEdge)
    topContactY: topBoundaryY
    inset: edge === LiquidDrawer.Edge.Top ? topBoundaryY : 0
    offset: !horizontalEdge && DebugState.drawerAlignment === "start" ? topBoundaryY : 0
    contentWidth: 360
    contentHeight: 244

    Column {
        anchors {
            fill: parent
            margins: 24
        }
        spacing: 11

        Text {
            text: "EDGE DRAWER / " + root.edgeName + " / " + root.alignmentName
            color: Theme.foreground
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.weight: Font.Bold
            font.letterSpacing: 0.8
        }

        Text {
            width: parent.width
            text: "A drawer is a persistent screen-edge surface that stays open until closed. Its frame continues beyond touched edges while content remains on-screen."
            color: Theme.foreground
            opacity: 0.62
            wrapMode: Text.Wrap
            font.family: Theme.fontFamily
            font.pixelSize: 11
            lineHeight: 1.2
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.foreground
            opacity: 0.1
        }

        Text {
            width: parent.width
            text: {
                const describe = rect => {
                    const origin = `${Math.round(rect.x)}, ${Math.round(rect.y)}`;
                    return `${origin}  ${Math.round(rect.width)} × ${Math.round(rect.height)}`;
                };
                return `frame  ${describe(root.targetRect)}\ncontent  ${describe(root.contentRect)}`;
            }
            color: Theme.foreground
            opacity: 0.46
            font.family: Theme.fontFamily
            font.pixelSize: 10
            lineHeight: 1.25
        }

        LiquidLabAction {
            width: parent.width
            label: "Close drawer"
            detail: "Edge and alignment are in the debug panel"
            onTriggered: root.hide()
        }
    }
}
