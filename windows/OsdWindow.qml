pragma ComponentBehavior: Bound

import Quickshell.Wayland
import qs.liquid
import qs.ui.liquid

// The readouts of one monitor, mapped from the first request through the closing
// animation. Only the sound readout takes input.
LiquidSurface {
    id: root

    property bool _windowActive: false

    surfaceNamespace: "minishell-osd"
    surfaceLayer: WlrLayer.Overlay
    keyboardFocusMode: WlrKeyboardFocus.None
    maxShapes: 1
    maxInputRegions: 1
    visible: root._windowActive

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
