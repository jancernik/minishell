pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.debug
import qs.theme

// Full-screen overlay that takes input only over the panel, so dragging moves
// the panel inside the surface and the surface itself stays put. While a
// dropdown is open the whole screen takes input, so a click outside closes it.
// There is one per screen and only the panel's monitor shows it; a layer
// window's screen is never changed after creation.
// Quickshell's type information exports PanelWindow only as an interface;
// the display backend registers the creatable type at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: root

    required property var modelData

    screen: modelData
    visible: DebugState.panelVisible && modelData.name === DebugState.monitor
    color: "transparent"
    exclusiveZone: 0

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    WlrLayershell.namespace: "minishell-debug"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    mask: Region {
        x: panel.popupOpen ? 0 : panel.x
        y: panel.popupOpen ? 0 : panel.y
        width: panel.popupOpen ? root.width : panel.width
        height: panel.popupOpen ? root.height : panel.height
    }

    DebugPanel {
        id: panel

        x: 16
        y: Theme.barHeight + 16
        maximumHeight: root.height - y - 16
    }
}
