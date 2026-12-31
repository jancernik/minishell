pragma ComponentBehavior: Bound

import Quickshell.Wayland
import qs.ui.liquid

// Passive overlay, mapped from the first request through the closing animation.
RaisedSurface {
    id: root

    property bool _windowActive: false

    surfaceNamespace: "minishell-osd"
    keyboardFocusMode: WlrKeyboardFocus.None
    maxShapes: 1
    maxInputRegions: 0
    wanted: root._windowActive

    OsdDrawer {
        id: osd

        onOpenChanged: {
            if (open)
                root._windowActive = true;
        }
        onClosed: {
            if (!open)
                root._windowActive = false;
        }
    }
}
