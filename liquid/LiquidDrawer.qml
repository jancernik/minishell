pragma ComponentBehavior: Bound

import QtQuick
import "LiquidGeometry.js" as LiquidGeometry

// A panel attached to a screen edge, or to the bar when its surface has one.
// The frame bleeds through every screen edge it touches while content stays in
// its on-screen viewport.
LiquidContainer {
    id: root

    enum Edge {
        Top,
        Right,
        Bottom,
        Left
    }

    property int alignment: Qt.AlignLeft | Qt.AlignTop
    // The bottom of the bar, or 0 for the screen edge. A top drawer hangs from
    // it, and a side drawer aligned to the top starts below it.
    property real contactY: liquidSurface?.contactY ?? 0
    property real offset: !_alongX && !(alignment & (Qt.AlignBottom | Qt.AlignVCenter)) ? contactY : 0
    // Where along the edge the panel comes from, such as the icon that opened
    // it, and how wide it is there. NaN comes from the panel's held side or its
    // middle.
    property real emergeFrom: NaN
    property real emergeWidth: 72

    readonly property real sceneWidth: liquidSurface?.width ?? parent?.width ?? 0
    readonly property real sceneHeight: liquidSurface?.height ?? parent?.height ?? 0
    readonly property bool _alongX: LiquidGeometry.runsAlongX(edge)
    readonly property bool _belowBar: !_alongX && contactY > 0 && contentRect.y <= contactY + 0.5
    // Enough to keep the frame's far side and its radius out of view.
    readonly property int _edgeBleed: 40

    placementValid: sceneWidth > 0 && sceneHeight > 0
    edge: LiquidDrawer.Edge.Top
    contactLine: [contactY, sceneWidth, sceneHeight, 0][edge]
    onBar: edge === LiquidDrawer.Edge.Top && contactY > 0
    besideBar: _belowBar
    startHeld: _belowBar || (_alongX ? contentRect.x : contentRect.y) <= 0.5
    endHeld: {
        const rect = contentRect;
        return _alongX ? rect.x + rect.width >= sceneWidth - 0.5 : rect.y + rect.height >= sceneHeight - 0.5;
    }

    contentRect: {
        const size = Qt.size(resolvedContentWidth, resolvedContentHeight);
        const inset = edge === LiquidDrawer.Edge.Top ? contactY : 0;
        return LiquidGeometry.drawerTarget(edge, alignment, inset, offset, size, Qt.size(sceneWidth, sceneHeight));
    }
    targetRect: LiquidGeometry.drawerFrame(contentRect, _edgeBleed, sceneWidth, sceneHeight)
    closedRect: LiquidGeometry.drawerClosed(edge, targetRect, contactLine, emergeFrom, emergeWidth, startHeld, endHeld)
}
