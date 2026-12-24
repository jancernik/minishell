pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.ui

// One click-through strip along the top or bottom edge, with a corner mask at
// each end. Every window costs a render thread and its own graphics resources,
// so the two corners of an edge share one.
// Quickshell's type information exports PanelWindow only as an interface;
// the display backend registers the creatable type at runtime.
PanelWindow { // qmllint disable uncreatable-type
    id: root

    required property bool top
    readonly property int surfaceSize: 64

    color: "transparent"
    implicitHeight: surfaceSize
    exclusiveZone: 0

    anchors.top: root.top
    anchors.bottom: !root.top
    anchors.left: true
    anchors.right: true

    WlrLayershell.namespace: "minishell-screen-corner"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {}

    component Corner: ScreenCornerMask {
        width: root.surfaceSize
        height: root.surfaceSize
        visible: ScreenShape.radius > 0
        radius: ScreenShape.radius
        color: Theme.corner
    }

    Corner {
        anchors.left: parent.left
        corner: root.top ? ScreenCornerMask.TopLeft : ScreenCornerMask.BottomLeft
    }

    Corner {
        anchors.right: parent.right
        corner: root.top ? ScreenCornerMask.TopRight : ScreenCornerMask.BottomRight
    }
}
