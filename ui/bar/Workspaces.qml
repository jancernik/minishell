pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme

Item {
    id: root

    // The monitor's MonitorWorkspaces.
    required property var workspaces
    // Whether the dot of the workspace on screen does something.
    property bool currentOpens: false

    // The dot of the workspace on screen was clicked.
    signal currentActivated(bool touch)

    readonly property int activeIndex: workspaces.activeIndex
    readonly property int workspaceCount: workspaces.count

    readonly property int normalSlotWidth: Theme.workspaceDotSize + 2 * Theme.workspaceGap
    readonly property int activeSlotWidth: Theme.workspaceActiveWidth + 2 * Theme.workspaceGap
    readonly property int activeExtraWidth: activeSlotWidth - normalSlotWidth
    readonly property int sceneWidth: workspaceCount > 0 ? workspaceCount * normalSlotWidth + activeExtraWidth : 0

    implicitWidth: 2 * Theme.workspacePaddingX + sceneWidth
    implicitHeight: Theme.barHeight

    function workspaceX(index: int): real {
        const baseX = index * normalSlotWidth;
        return baseX + Theme.workspaceGap + (index > activeIndex ? activeExtraWidth : 0);
    }

    component WorkspaceTransition: NumberAnimation {
        duration: Theme.workspaceTransitionDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.42, 0, 0.58, 1, 1, 1]
    }

    Repeater {
        model: root.workspaceCount

        delegate: Item {
            id: slot

            required property int index

            readonly property int workspaceId: root.workspaces.workspaceId(index)
            readonly property bool active: workspaceId === root.workspaces.activeId
            // The service discards requests made on an active workspace.
            readonly property bool attention: !slot.active && HyprlandService.isWorkspaceAttention(workspaceId)
            readonly property int attentionRevision: HyprlandService.attentionRevisionFor(workspaceId)
            property real attentionProgress: 1
            readonly property bool occupied: HyprlandService.workspaceOccupied(workspaceId)

            x: Theme.workspacePaddingX + root.workspaceX(index)
            y: 0
            width: Theme.workspaceDotSize
            height: root.height

            onAttentionChanged: {
                if (attention) {
                    attentionPulse.restart();
                } else {
                    attentionPulse.stop();
                    attentionProgress = 1;
                }
            }

            onAttentionRevisionChanged: {
                if (attention)
                    attentionPulse.restart();
            }

            Behavior on x {
                enabled: !Config.applyingValues

                WorkspaceTransition {}
            }

            SequentialAnimation on attentionProgress {
                id: attentionPulse

                running: false
                loops: Animation.Infinite

                WorkspaceTransition {
                    from: 1
                    to: 0
                    duration: Theme.workspaceAttentionPulseDuration
                }

                WorkspaceTransition {
                    from: 0
                    to: 1
                    duration: Theme.workspaceAttentionPulseDuration
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: Theme.workspaceDotSize
                height: Theme.workspaceDotSize
                scale: slot.occupied || slot.attention ? 1 : Theme.workspaceEmptyScale
                radius: height / 2
                color: slot.attention ? Theme.attention : Theme.foreground
                opacity: {
                    if (slot.active)
                        return 0;
                    const resting = slot.occupied ? Theme.workspaceOccupiedOpacity : Theme.workspaceEmptyOpacity;
                    return slot.attention ? resting + (1 - resting) * slot.attentionProgress : resting;
                }

                Behavior on scale {
                    enabled: !Config.applyingValues

                    WorkspaceTransition {}
                }
                Behavior on opacity {
                    enabled: !slot.attention && !Config.applyingValues

                    NumberAnimation {
                        duration: Theme.workspaceTransitionDuration
                    }
                }
            }
        }
    }

    Rectangle {
        visible: root.workspaceCount > 0
        x: Theme.workspacePaddingX + root.workspaceX(root.activeIndex)
        y: (root.height - height) / 2
        width: Theme.workspaceActiveWidth
        height: Theme.workspaceDotSize
        radius: height / 2
        color: Theme.foreground

        Behavior on x {
            enabled: !Config.applyingValues

            WorkspaceTransition {}
        }
    }

    Repeater {
        model: root.workspaceCount

        delegate: MouseArea {
            id: hitbox

            required property int index

            readonly property int workspaceId: root.workspaces.workspaceId(index)
            readonly property bool active: workspaceId === root.workspaces.activeId
            // Goes to its workspace, which is not on screen.
            readonly property bool goes: !active || root.workspaces.away
            readonly property int visualWidth: active ? Theme.workspaceActiveWidth : Theme.workspaceDotSize

            x: Theme.workspacePaddingX + root.workspaceX(index) - Theme.workspaceGap
            y: 0
            width: visualWidth + 2 * Theme.workspaceGap
            height: root.height
            hoverEnabled: true
            cursorShape: goes || root.currentOpens ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: mouse => {
                if (goes)
                    HyprlandService.focusWorkspace(workspaceId);
                else
                    root.currentActivated(mouse.source !== Qt.MouseEventNotSynthesized);
            }

            Behavior on x {
                enabled: !Config.applyingValues

                WorkspaceTransition {}
            }

            Behavior on width {
                enabled: !Config.applyingValues

                WorkspaceTransition {}
            }
        }
    }
}
