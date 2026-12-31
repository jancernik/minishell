import QtQuick
import Quickshell
import qs.theme

// The numbered workspaces of one monitor and which of them is on screen.
QtObject {
    id: root

    required property ShellScreen screen
    readonly property int count: Theme.workspacesPerMonitor
    readonly property int activeId: HyprlandService.activeWorkspaceIdFor(screen)
    // split-monitor-workspaces assigns each monitor a contiguous ID block.
    readonly property int firstId: Math.floor((Math.max(activeId, 1) - 1) / count) * count + 1
    readonly property int activeIndex: Math.max(0, Math.min(count - 1, activeId - firstId))
    // A workspace without a number is on screen, and the last one with a number
    // still counts as active.
    readonly property bool away: HyprlandService.unnumberedMonitors.includes(screen?.name ?? "")

    function workspaceId(index: int): int {
        return firstId + index;
    }
}
