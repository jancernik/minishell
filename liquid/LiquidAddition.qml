import QtQuick

// Shapes that a module adds to the chrome window of one monitor. They go before the
// window does.
LiquidShapeGroup {
    id: root

    // The ChromeWindow, or null once its monitor is gone.
    required property var surface

    parent: root.surface?.contentItem ?? null
    Component.onDestruction: {
        // They let go of the window while their bindings still work.
        for (const shape of root.children.filter(child => child.isLiquidContainer === true)) {
            shape.liquidSurface = null;
            shape.parent = null;
        }
    }
}
