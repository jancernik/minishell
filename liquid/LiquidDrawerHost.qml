import QtQuick

// A drawer that a module hangs from the bar of one monitor. The window treats it like the
// bar's own: one of them is open at a time, and its LiquidDismissal closes it.
LiquidAddition {
    id: root

    // A LiquidDrawerGroup among the children, with its LiquidDismissal as `dismissal`.
    required property var drawer
    // Brings the bar into view when it is hidden or covered.
    property bool needsBar: false
    // Raises the window for a fullscreen window that is about to come below it.
    property bool aboveWindows: false
    // Whether the dot of the workspace on screen opens this.
    property bool opensFromWorkspaces: false

    // That dot was clicked, or tapped.
    signal currentWorkspaceActivated(bool touch)

    // The drawers of the window order themselves.
    z: root.drawer.z
    Component.onCompleted: root.surface?.addDrawer(root)
    Component.onDestruction: root.surface?.removeDrawer(root)

    Connections {
        target: root.drawer

        function onOpenChanged(): void {
            if (root.drawer.open)
                root.surface?.closeOthers(root.drawer);
        }
    }
}
