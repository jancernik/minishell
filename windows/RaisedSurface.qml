pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import qs.liquid
import qs.services

// A surface above fullscreen windows and the panels of modules, mapped only while it is `wanted`.
LiquidSurface {
    id: root

    property bool wanted: false
    // Off for a moment, to be mapped above the others.
    property bool raising: false
    readonly property bool besidePanel: LiquidRegistry.chromeFor(root.monitorName)?.panelLifted ?? false

    surfaceLayer: WlrLayer.Overlay
    visible: root.wanted && !root.raising

    // An open panel brings the chrome to this layer, where the surface that came last lies
    // on top.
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
}
