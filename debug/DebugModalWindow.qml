pragma ComponentBehavior: Bound

import QtQuick
import qs.debug
import qs.liquid
import qs.theme

LiquidModalSurface {
    id: root

    dismissOnOutsideClick: DebugState.modalDismiss

    LiquidDrawer {
        id: preview

        presentationId: "debug-liquid-modal-drawer"
        readonly property bool horizontalEdge: edge === LiquidDrawer.Edge.Top || edge === LiquidDrawer.Edge.Bottom

        edge: DebugState.edge(DebugState.modalEdge)
        alignment: DebugState.alignment(DebugState.modalAlignment, horizontalEdge)
        inset: 0
        contentWidth: 348
        contentHeight: 246

        Column {
            anchors {
                fill: parent
                margins: 24
            }
            spacing: 13

            Text {
                text: "SYSTEM / PREVIEW"
                color: Theme.attention
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1
            }
            Text {
                text: "Power drawer"
                color: Theme.foreground
                font.family: Theme.fontFamily
                font.pixelSize: 19
                font.weight: Font.Bold
            }
            Text {
                width: parent.width
                text: "A modal liquid surface over the shell and your desktop. This preview does not run power commands."
                color: Theme.foreground
                opacity: 0.7
                wrapMode: Text.Wrap
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
            Rectangle {
                width: parent.width
                height: 1
                color: Theme.foreground
                opacity: 0.12
            }
            LiquidLabAction {
                width: parent.width
                label: "Close preview"
                detail: root.dismissOnOutsideClick ? "Escape or click outside to dismiss" : "Escape to dismiss"
                onTriggered: root.hidePresentation(preview)
            }
        }
    }
}
