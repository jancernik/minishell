pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.theme
import qs.ui.components

// A still picture of a window, taken when this is created. A window on a hidden
// workspace does not redraw itself, so its last picture is all there is.
ClippingRectangle {
    id: root

    required property string address
    property int attempts: 0
    property bool asking: true

    radius: 3
    color: UiPalette.raised

    // Drawn at half the window's size and reduced from there with mipmaps, so
    // text stays readable instead of breaking up.
    ScreencopyView {
        id: view
        width: Math.max(root.width, sourceSize.width / 2)
        height: Math.max(root.height, sourceSize.height / 2)
        captureSource: root.asking ? HyprlandService.toplevelForAddress(root.address)?.wayland ?? null : null
        opacity: hasContent ? 1 : 0
        layer.enabled: hasContent
        layer.smooth: true
        layer.mipmap: true
        transform: Scale {
            xScale: root.width / Math.max(1, view.width)
            yScale: root.height / Math.max(1, view.height)
        }

        Behavior on opacity {
            enabled: UiMetrics.animate

            UiNumberMotion {}
        }
    }

    // Hyprland gives no picture of a window that is just changing size, and
    // says nothing. Letting go of the window for a moment asks again.
    Timer {
        interval: root.asking ? 120 : 1
        repeat: true
        running: !view.hasContent && root.attempts < 12
        onTriggered: {
            root.attempts++;
            root.asking = !root.asking;
        }
    }
}
