pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import qs.liquid
import qs.services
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
    visible: !root.raising && (alerts.alerts.length > 0 || alerts.presented)

    // Off for a moment, to be mapped above the others.
    property bool raising: false
    readonly property bool besidePanel: WebPanels.current !== "" && WebPanels.monitor === root.monitorName

    // A web panel brings the chrome above a fullscreen window, and the surface that was
    // mapped last lies on top.
    onBesidePanelChanged: {
        if (root.besidePanel && root.visible)
            raise.restart();
    }

    Timer {
        id: raise
        interval: 150
        onTriggered: {
            root.raising = true;
            Qt.callLater(() => root.raising = false);
        }
    }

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
