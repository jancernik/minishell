pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.services

// The workspace preview of one monitor, with the places where its pictures grow.
LiquidDrawerHost {
    id: root

    required property var modelData

    surface: root.modelData
    drawer: preview
    needsBar: preview.open || preview.lingering
    aboveWindows: preview.growsToFullscreen
    opensFromWorkspaces: true
    onCurrentWorkspaceActivated: touch => preview.toggleFromPointer(touch)

    // Where a workspace's picture grows, above the panels and below the bar. It is
    // the area windows can use, which a hidden bar leaves to them.
    Item {
        id: growingStage
        parent: root.surface?.contentItem ?? null
        z: 999999
        y: root.surface && !root.surface.barHidden ? root.surface.barHeight : 0
        width: parent?.width ?? 0
        height: (parent?.height ?? 0) - y
    }

    // Where the workspace being left stays in view, below the panels. LiquidSurface
    // paints their surfaces at -1000, so this lies deeper and hides none of them.
    Item {
        id: leavingCover
        parent: growingStage.parent
        z: -1001
        y: growingStage.y
        width: growingStage.width
        height: growingStage.height
    }

    MonitorWorkspaces {
        id: numbered
        screen: root.surface?.screen ?? null
    }

    WorkspacePreview {
        id: preview
        triggerHovered: root.surface?.barHovered ?? false
        workspaces: numbered
        dotsWidth: root.surface?.workspaceDotsWidth ?? 0
        livePictures: Config.boolValue("workspaces.preview.live", false)
        stage: growingStage
        cover: leavingCover
    }
}
