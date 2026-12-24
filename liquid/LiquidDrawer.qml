pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "LiquidGeometry.js" as LiquidGeometry

// A liquid presentation attached to a screen edge. The painted frame bleeds
// through every screen edge it touches while content stays in its on-screen
// viewport.
LiquidContainer {
    id: root

    enum Edge {
        Top,
        Right,
        Bottom,
        Left
    }

    property int edge: LiquidDrawer.Edge.Top
    property int alignment: Qt.AlignLeft | Qt.AlignTop
    property real inset: 0
    property real offset: 0
    property real parkDistance: Theme.morphRadius + 4
    property real cornerBleed: Theme.surfaceRadius
    // Share of its width, across the edge, a drawer has as it starts to emerge.
    property real emergeWidth: Theme.liquidEmergeWidth
    // Share of its width a corner drawer starts inside the side edge as well.
    property real cornerEmerge: Theme.liquidCornerEmerge
    // A position along the edge, such as the trigger that opened the drawer,
    // to emerge from. NaN emerges from the drawer's own placement.
    property real emergeFrom: NaN
    // Share of its width the drawer has as it emerges from `emergeFrom`.
    property real triggerEmergeWidth: Theme.liquidTriggerEmergeWidth
    // Screen-relative contact line for a filled surface above the drawer.
    property real topContactY: 0

    readonly property real sceneWidth: liquidSurface?.width ?? parent?.width ?? 0
    readonly property real sceneHeight: liquidSurface?.height ?? parent?.height ?? 0

    placementValid: sceneWidth > 0 && sceneHeight > 0
    readonly property real attachmentGap: {
        if (edge === LiquidDrawer.Edge.Top)
            return currentRect.y - topContactY;
        if (edge === LiquidDrawer.Edge.Right)
            return sceneWidth - currentRect.x - currentRect.width;
        if (edge === LiquidDrawer.Edge.Bottom)
            return sceneHeight - currentRect.y - currentRect.height;
        return currentRect.x;
    }
    readonly property real edgeCornerRadius: attachmentGap < radius ? Math.max(0, attachmentGap) : -1
    readonly property real topContactRadius: {
        const gap = currentRect.y - topContactY;
        return topContactY > 0 && gap < radius ? Math.max(0, gap) : -1;
    }

    function contactCornerRadius(onEdge: bool, onTop: bool): real {
        const edgeRadius = onEdge ? edgeCornerRadius : -1;
        const topRadius = onTop ? topContactRadius : -1;
        if (edgeRadius < 0)
            return topRadius;
        return topRadius < 0 ? edgeRadius : Math.min(edgeRadius, topRadius);
    }

    contentRect: {
        const size = Qt.size(resolvedContentWidth, resolvedContentHeight);
        return LiquidGeometry.drawerTarget(edge, alignment, inset, offset, size, Qt.size(sceneWidth, sceneHeight));
    }
    targetRect: LiquidGeometry.drawerFrame(contentRect, cornerBleed, sceneWidth, sceneHeight)
    closedRect: {
        const closed = LiquidGeometry.drawerClosed(edge, targetRect, parkDistance, sceneWidth, sceneHeight);
        if (Number.isFinite(emergeFrom))
            return LiquidGeometry.drawerBud(edge, closed, triggerEmergeWidth, sceneWidth, sceneHeight, emergeFrom);
        const bud = LiquidGeometry.drawerBud(edge, closed, emergeWidth, sceneWidth, sceneHeight);
        return LiquidGeometry.drawerCorner(edge, bud, cornerEmerge, sceneWidth, sceneHeight);
    }
    contentMotion: LiquidContainer.ContentMotion.FollowFrame
    // Along the travel the content follows partway. Across it the content
    // holds still while the frame widens from its emerging width.
    contentOrigin: [Item.Top, Item.Right, Item.Bottom, Item.Left][edge] ?? Item.Center
    contentTravelX: edge === LiquidDrawer.Edge.Top || edge === LiquidDrawer.Edge.Bottom ? 0 : Theme.liquidContentTravel
    contentTravelY: edge === LiquidDrawer.Edge.Top || edge === LiquidDrawer.Edge.Bottom ? Theme.liquidContentTravel : 0

    // Edge-facing corners relax continuously as the frame moves away.
    topLeftRadius: contactCornerRadius(edge === LiquidDrawer.Edge.Top || edge === LiquidDrawer.Edge.Left, true)
    topRightRadius: contactCornerRadius(edge === LiquidDrawer.Edge.Top || edge === LiquidDrawer.Edge.Right, true)
    bottomRightRadius: contactCornerRadius(edge === LiquidDrawer.Edge.Bottom || edge === LiquidDrawer.Edge.Right, false)
    bottomLeftRadius: contactCornerRadius(edge === LiquidDrawer.Edge.Bottom || edge === LiquidDrawer.Edge.Left, false)

    Behavior on topContactY {
        enabled: root.presented && root.duration > 0 && !Config.applyingValues

        NumberAnimation {
            duration: root.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: UiMetrics.motionCurve
        }
    }
}
