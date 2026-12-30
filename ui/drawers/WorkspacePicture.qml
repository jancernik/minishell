pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.theme

// A workspace as it looks below the bar: the wallpaper and its windows in their
// places. It keeps its proportions at any size.
ClippingRectangle {
    id: root

    required property var windows
    required property WorkspaceBackdrop backdrop
    readonly property real reduction: width / Math.max(1, backdrop.screenSize.width)
    // The bar's height at this size. The wallpaper continues behind the bar.
    readonly property real barHeight: backdrop.barHeight * reduction

    color: UiPalette.surface

    component Wallpaper: Image {
        y: -root.barHeight
        width: root.width
        height: root.height + root.barHeight
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }

    Wallpaper {
        source: root.backdrop.image
        sourceSize: root.backdrop.previewSize
    }
    Wallpaper {
        source: root.backdrop.detailed ? root.backdrop.image : ""
        sourceSize: root.backdrop.screenSize
    }

    Repeater {
        model: ScriptModel {
            values: root.windows
            objectProp: "address"
        }

        delegate: WindowPicture {
            required property var modelData

            address: modelData.address
            backdrop: root.backdrop.blurred
            backdropArea: root.backdrop.areaBehind(modelData)
            x: modelData.x * root.width
            y: modelData.y * root.height
            width: modelData.width * root.width
            height: modelData.height * root.height
            radius: modelData.fullscreen ? 0 : HyprlandService.windowRounding * root.reduction
        }
    }
}
