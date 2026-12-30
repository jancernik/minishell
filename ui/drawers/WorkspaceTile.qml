pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import qs.services
import qs.theme
import qs.ui.components

// One workspace in the preview: its windows in their places, its number and
// the window used last. The workspace on screen takes the selected fill.
Controls.AbstractButton {
    id: root

    required property int workspaceId
    // The number its key has on this monitor.
    required property int number
    required property bool current
    required property real pictureHeight
    // Whether to hold pictures of the windows. They take graphics memory.
    required property bool pictures
    readonly property var windows: HyprlandService.windows.filter(window => window.workspace === workspaceId)
    readonly property bool attention: !current && HyprlandService.isWorkspaceAttention(workspaceId)
    readonly property var latest: windows.slice().sort((a, b) => a.focusOrder - b.focusOrder)[0] ?? null

    padding: UiMetrics.gap
    Accessible.name: "Workspace " + number
    Accessible.description: latest?.title ?? "Empty"

    background: UiTonalFill {
        radius: UiMetrics.cardRadius
        selected: root.current
        hovered: root.hovered
    }

    UiFocusRing {
        objectName: "focus-ring"
        anchors.fill: parent
        anchors.margins: -4
        targetRadius: UiMetrics.cardRadius
        visible: root.visualFocus
    }

    UiPointerCursor {
        enabled: root.enabled
    }

    contentItem: Item {
        implicitHeight: root.pictureHeight + UiMetrics.gap + caption.implicitHeight

        Rectangle {
            id: screen
            width: parent.width
            height: root.pictureHeight
            radius: UiMetrics.iconRadius
            color: UiPalette.surface
            clip: true

            Repeater {
                model: ScriptModel {
                    values: root.pictures ? root.windows : []
                    objectProp: "address"
                }

                delegate: WindowPicture {
                    required property var modelData
                    address: modelData.address
                    x: modelData.x * screen.width
                    y: modelData.y * screen.height
                    width: modelData.width * screen.width
                    height: modelData.height * screen.height
                }
            }
        }
        Row {
            id: caption
            anchors.bottom: parent.bottom
            x: 2
            width: parent.width - 4
            spacing: UiMetrics.gap

            UiText {
                id: numberText
                variant: "value"
                text: String(root.number)
                color: {
                    if (root.attention)
                        return UiPalette.attention;
                    return root.current ? UiPalette.foreground : UiPalette.muted;
                }
            }
            UiText {
                width: parent.width - numberText.width - parent.spacing
                variant: "detail"
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                text: root.latest?.title ?? ""
                color: root.current ? UiPalette.foreground : UiPalette.quiet
            }
        }
    }
}
