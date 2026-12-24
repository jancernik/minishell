pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.debug
import qs.services
import qs.theme
import qs.ui.components

// Pane buttons for the linked drawer demo. A click opens a pane, or closes
// the drawer from the active pane; hovering another button while the drawer
// is open morphs it to that pane.
Item {
    id: root

    readonly property var drawer: LiquidRegistry.presentation("debug-liquid-linked-drawer", DebugState.monitor)
    readonly property var panes: [
        {
            id: "overview",
            label: "Overview"
        },
        {
            id: "geometry",
            label: "Geometry"
        },
        {
            id: "motion",
            label: "Motion"
        }
    ]

    implicitWidth: 320
    implicitHeight: UiMetrics.rowMinHeight

    RowLayout {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: UiMetrics.rowPadding - 4
            rightMargin: UiMetrics.rowPadding - 4
        }
        spacing: 4

        Repeater {
            model: root.panes

            delegate: UiButton {
                id: paneButton

                required property var modelData
                readonly property bool active: (root.drawer?.open ?? false) && root.drawer.activePaneId === modelData.id

                Layout.fillWidth: true
                enabled: root.drawer !== null
                variant: active ? "primary" : "normal"
                text: modelData.label
                onHoveredChanged: {
                    if (hovered && !active && root.drawer?.open)
                        root.drawer.showPane(modelData.id);
                }
                onClicked: {
                    if (active)
                        root.drawer.hide();
                    else
                        root.drawer.showPane(modelData.id);
                }
            }
        }
    }
}
