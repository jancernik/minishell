pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.theme

Item {
    id: root

    required property ShellScreen screen

    // The dot of the workspace on screen was clicked.
    signal currentActivated(bool touch)

    readonly property int activeWorkspaceId: HyprlandService.activeWorkspaceIdFor(screen)
    // split-monitor-workspaces assigns each monitor a contiguous ID block.
    readonly property int workspaceBase: {
        const block = Math.floor((Math.max(activeWorkspaceId, 1) - 1) / Theme.workspacesPerMonitor);
        return block * Theme.workspacesPerMonitor;
    }
    readonly property int activeIndex: {
        const offset = activeWorkspaceId - workspaceBase - 1;
        return Math.max(0, Math.min(Theme.workspacesPerMonitor - 1, offset));
    }
    readonly property int workspaceCount: Theme.workspacesPerMonitor
    // A workspace without a number is on screen, and the dot of the last one with
    // a number still shows as active.
    readonly property bool away: HyprlandService.unnumberedMonitors.includes(screen?.name ?? "")

    readonly property int normalSlotWidth: Theme.workspaceDotSize + 2 * Theme.workspaceGap
    readonly property int activeSlotWidth: Theme.workspaceActiveWidth + 2 * Theme.workspaceGap
    readonly property int activeExtraWidth: activeSlotWidth - normalSlotWidth
    readonly property int sceneWidth: workspaceCount > 0 ? workspaceCount * normalSlotWidth + activeExtraWidth : 0

    implicitWidth: 2 * Theme.workspacePaddingX + sceneWidth
    implicitHeight: Theme.barHeight

    function workspaceId(index: int): int {
        return workspaceBase + index + 1;
    }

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

            readonly property int workspaceId: root.workspaceId(index)
            readonly property bool active: workspaceId === root.activeWorkspaceId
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

            readonly property int workspaceId: root.workspaceId(index)
            readonly property bool active: workspaceId === root.activeWorkspaceId
            readonly property int visualWidth: active ? Theme.workspaceActiveWidth : Theme.workspaceDotSize

            x: Theme.workspacePaddingX + root.workspaceX(index) - Theme.workspaceGap
            y: 0
            width: visualWidth + 2 * Theme.workspaceGap
            height: root.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            onClicked: mouse => {
                if (active && !root.away)
                    root.currentActivated(mouse.source !== Qt.MouseEventNotSynthesized);
                else
                    HyprlandService.focusWorkspace(workspaceId);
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
