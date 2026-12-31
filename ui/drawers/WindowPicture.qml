pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.theme
import qs.ui.components

// A picture of a window, taken when this is created and again when the window
// changes size, or all the time while `live`. A window on a hidden workspace does
// not redraw itself, so its last picture is all there is. A window can be transparent, so the blurred
// wallpaper shows through it.
ClippingRectangle {
    id: root

    required property string address
    // The blurred wallpaper of the whole monitor, and the part behind the window.
    required property Item backdrop
    required property rect backdropArea
    property bool live: false
    // Without a picture only the background shows.
    property bool pictured: true
    readonly property bool complete: view.opacity === 1
    readonly property var toplevel: root.pictured ? HyprlandService.toplevelForAddress(root.address) : null
    property int attempts: 0
    property bool asking: true
    // The window's size on its monitor, which stays the same while the picture
    // itself is scaled.
    readonly property size windowSize: Qt.size(backdropArea.width, backdropArea.height)
    property int retakes: 0

    onWindowSizeChanged: retakes = 3

    color: backdrop === null ? UiPalette.raised : "transparent"

    ShaderEffectSource {
        anchors.fill: parent
        visible: root.backdrop !== null
        sourceItem: root.backdrop
        sourceRect: root.backdropArea
        smooth: true
    }

    // Drawn at half the window's size or more and reduced from there with
    // mipmaps, so text stays readable instead of breaking up.
    ScreencopyView {
        id: view
        live: root.live
        width: Math.max(root.width, sourceSize.width / 2)
        height: Math.max(root.height, sourceSize.height / 2)
        captureSource: root.asking ? root.toplevel?.wayland ?? null : null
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

    // A window takes a while to draw itself at a new size.
    Timer {
        interval: 250
        repeat: true
        running: root.retakes > 0
        onTriggered: {
            root.retakes--;
            root.attempts = 0;
            view.captureFrame();
        }
    }

    // Hyprland gives no picture of a window that is just changing size, and
    // says nothing. Letting go of the window for a moment asks again.
    Timer {
        interval: root.asking ? 120 : 1
        repeat: true
        running: root.pictured && !view.hasContent && root.attempts < 12
        onTriggered: {
            root.attempts++;
            root.asking = !root.asking;
        }
    }
}
