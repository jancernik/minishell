pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import qs.liquid
import qs.ui.drawers

// Critical notifications above a fullscreen window. They need a surface of
// their own: a covered surface gets no frames, and Quickshell sends a layer
// change only with a frame, so the chrome could stay below the window. Mapped
// only while there is something to show.
LiquidSurface {
    id: root

    surfaceNamespace: "minishell-notifications"
    surfaceLayer: WlrLayer.Overlay
    maxShapes: 1
    maxInputRegions: 1
    fullScreenInput: alerts.typing
    visible: alerts.alerts.length > 0 || alerts.presented

    // While a reply is typed, a click elsewhere only ends the typing.
    MouseArea {
        z: -1
        anchors.fill: parent
        enabled: root.fullScreenInput
        onPressed: alerts.releaseKeyboard()
    }

    NotificationAlerts {
        id: alerts
        monitorName: root.monitorName
    }
}
