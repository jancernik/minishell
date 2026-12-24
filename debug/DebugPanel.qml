pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.debug
import qs.theme
import qs.ui.components
import qs.ui.settings

// Floating development panel: presentation triggers, lab parameters and mock
// status values. Dragging the header moves it within its parent.
Item {
    id: root

    property real maximumHeight: 600
    readonly property bool popupOpen: {
        const overlay = Controls.Overlay.overlay;
        return overlay !== null && overlay.visibleChildren.length > 0;
    }

    component Section: Column {
        id: section

        property string title: ""
        default property alias rows: card.content

        width: parent.width
        spacing: 4

        UiSectionTitle {
            width: parent.width
            visible: section.title !== ""
            title: section.title
        }
        UiCard {
            id: card
            width: parent.width
        }
    }

    component Setting: SettingRow {
        width: parent.width
        compact: true
    }

    width: 400
    height: header.height + (DebugState.panelCollapsed ? 0 : body.height)

    RectangularShadow {
        anchors.fill: surface
        offset.y: 6
        blur: 24
        radius: surface.radius
        color: Qt.rgba(0, 0, 0, 0.6)
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        radius: UiMetrics.cardRadius
        color: UiPalette.surface
    }

    Item {
        id: header
        width: parent.width
        height: 52

        DragHandler {
            target: root
            cursorShape: Qt.ClosedHandCursor
            xAxis.minimum: 0
            xAxis.maximum: (root.parent?.width ?? root.width) - root.width
            yAxis.minimum: 0
            yAxis.maximum: (root.parent?.height ?? root.height) - root.height
        }

        HoverHandler {
            cursorShape: Qt.OpenHandCursor
        }

        UiIcon {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            name: "bug"
            iconSize: 18
        }

        UiText {
            anchors.left: parent.left
            anchors.leftMargin: 44
            anchors.verticalCenter: parent.verticalCenter
            variant: "title"
            text: "Debug"
        }

        UiIconButton {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            compact: true
            variant: "quiet"
            iconName: "chevron"
            rotation: DebugState.panelCollapsed ? 90 : -90
            accessibleLabel: DebugState.panelCollapsed ? "Expand debug panel" : "Collapse debug panel"
            onClicked: DebugState.panelCollapsed = !DebugState.panelCollapsed
        }
    }

    Item {
        id: body
        y: header.height
        width: parent.width
        height: Math.min(tabs.height + 8 + content.height + 16, Math.max(120, root.maximumHeight - header.height))
        visible: !DebugState.panelCollapsed
        clip: true

        UiSegmented {
            id: tabs
            x: 16
            width: parent.width - 32
            model: ["Lab", "Mock"]
            Accessible.name: "Debug section"
        }

        Flickable {
            id: flick
            y: tabs.height + 8
            width: parent.width
            height: parent.height - y
            contentHeight: content.height + 16
            boundsBehavior: Flickable.StopAtBounds

            Controls.ScrollBar.vertical: UiScrollBar {
                policy: flick.contentHeight > flick.height ? Controls.ScrollBar.AsNeeded : Controls.ScrollBar.AlwaysOff
            }

            Column {
                id: content
                x: 16
                width: parent.width - 32
                spacing: 14

                Section {
                    visible: tabs.currentIndex === 0 && Quickshell.screens.length > 1

                    UiControlRow {
                        width: parent.width
                        title: "Monitor"
                        controlWidth: 150

                        UiSelect {
                            Layout.fillWidth: true
                            model: Quickshell.screens.map(screen => screen.name)
                            currentIndex: model.indexOf(DebugState.monitor)
                            Accessible.name: "Monitor"
                            onActivated: index => DebugState.panelMonitor = model[index]
                        }
                    }
                }

                Section {
                    title: "Presentations"
                    visible: tabs.currentIndex === 0

                    DebugPresentationRow {
                        width: parent.width
                        title: "Edge drawer"
                        presentationId: "debug-liquid-drawer"
                    }
                    DebugPresentationRow {
                        width: parent.width
                        title: "UI gallery"
                        presentationId: "debug-ui-components"
                    }
                    DebugPresentationRow {
                        width: parent.width
                        title: "Modal"
                        presentationId: "debug-liquid-modal-drawer"
                    }
                }

                Section {
                    title: "Linked drawer"
                    visible: tabs.currentIndex === 0

                    DebugLinkedRow {
                        width: parent.width
                    }
                }

                Section {
                    title: "OSD"
                    visible: tabs.currentIndex === 0

                    DebugOsdRow {
                        width: parent.width
                    }
                }

                Section {
                    title: "Edge drawer"
                    visible: tabs.currentIndex === 0

                    Setting {
                        path: "debug.liquidDrawerEdge"
                    }
                    Setting {
                        path: "debug.liquidDrawerAlignment"
                    }
                }

                Section {
                    title: "Modal"
                    visible: tabs.currentIndex === 0

                    Setting {
                        path: "debug.liquidModalEdge"
                    }
                    Setting {
                        path: "debug.liquidModalAlignment"
                    }
                    Setting {
                        path: "debug.liquidModalDismiss"
                    }
                }

                Section {
                    title: "Field probe"
                    visible: tabs.currentIndex === 0

                    Setting {
                        path: "debug.liquidCard"
                    }
                    Setting {
                        path: "debug.liquidCardPosition"
                    }
                }

                Section {
                    title: "Capacity"
                    visible: tabs.currentIndex === 0

                    Setting {
                        path: "debug.liquidStress"
                    }
                    Setting {
                        path: "debug.liquidStressCount"
                    }
                }

                Section {
                    visible: tabs.currentIndex === 1

                    Setting {
                        path: "debug.mock"
                    }
                }

                Section {
                    title: "Connectivity"
                    visible: tabs.currentIndex === 1

                    Setting {
                        path: "debug.bt"
                    }
                    Setting {
                        path: "debug.net"
                    }
                    Setting {
                        path: "debug.netStrength"
                    }
                }

                Section {
                    title: "Audio"
                    visible: tabs.currentIndex === 1

                    Setting {
                        path: "debug.volume"
                    }
                    Setting {
                        path: "debug.volumeMuted"
                    }
                    Setting {
                        path: "debug.micVolume"
                    }
                    Setting {
                        path: "debug.micMuted"
                    }
                }

                Section {
                    title: "Battery"
                    visible: tabs.currentIndex === 1

                    Setting {
                        path: "debug.batteryPresent"
                    }
                    Setting {
                        path: "debug.batteryPercent"
                    }
                    Setting {
                        path: "debug.batteryCharging"
                    }
                }
            }
        }
    }
}
