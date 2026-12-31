pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import "LiquidGeometry.js" as LiquidGeometry

// Panels that a module adds to the chrome window of one monitor. The window treats them
// like its own: at most one panel is open, a click outside closes it, and it stays above
// fullscreen windows. What the panels show can lie above the liquid field, so it is cut
// out where another shape lies over it.
LiquidShapeGroup {
    id: root

    // The ChromeWindow, or null once its monitor is gone.
    required property var surface
    property bool open: false
    readonly property var drawers: root.children.filter(child => child.isLiquidContainer === true)
    // Open, or still closing.
    readonly property bool presented: root.drawers.some(drawer => drawer.presented)
    readonly property var occluders: {
        return root.presented && root.surface ? root.surface.paintedOccluders.filter(shape => root.isUnder(shape)) : [];
    }

    // Another panel opened, or a click landed outside.
    signal hideRequested

    function covers(position: point): bool {
        return root.drawers.some(drawer => drawer.presented && drawer.covers(position));
    }

    function isUnder(shape: var): bool {
        if (root.drawers.includes(shape))
            return false;
        return root.drawers.some(drawer => drawer.presented && LiquidGeometry.overlap(shape, drawer.currentRect));
    }

    parent: root.surface?.contentItem ?? null
    // Below the bar's drawers, which are at 100 and above.
    z: 50
    layer.enabled: false
    layer.effect: LiquidBarMask {
        // The bar comes first, for the joins of what hangs from it.
        shapes: [...(root.surface?.barShapes ?? []), ...root.occluders]
        sceneSize: Qt.vector2d(root.width, root.height)
        screenRadii: Qt.vector4d(ScreenShape.radius, ScreenShape.radius, ScreenShape.radius, ScreenShape.radius)
        screenBleed: ScreenShape.fieldBleed
    }
    onOccludersChanged: occlusionToggle.restart()
    onOpenChanged: {
        if (root.open)
            root.surface?.closeOthers(root);
    }
    Component.onCompleted: root.surface?.addPanels(root)
    Component.onDestruction: {
        root.surface?.removePanels(root);
        // The panels let go of the window while their bindings still work.
        for (const drawer of root.drawers) {
            drawer.liquidSurface = null;
            drawer.parent = null;
        }
    }

    // Layer changes during shape discovery can recurse through the item tree.
    Timer {
        id: occlusionToggle
        interval: 0
        onTriggered: root.layer.enabled = root.occluders.length > 0
    }
}
