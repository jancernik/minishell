pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import qs.theme

// The chrome surface covers the whole screen and reserves nothing, so the bar's
// height is reserved here instead. The surface stays one pixel tall, so a bar
// height change moves the reservation without resizing any layer surface.
// Quickshell's type information exports PanelWindow only as an interface;
// the display backend registers the creatable type at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: root

    required property var modelData
    property bool barHidden: false

    screen: modelData
    color: "transparent"
    implicitHeight: 1
    exclusiveZone: barHidden ? 0 : Theme.barHeight

    anchors.top: true
    anchors.left: true
    anchors.right: true

    WlrLayershell.namespace: "minishell-bar-strut"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.exclusionMode: ExclusionMode.Normal
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}
}
