pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.modules.workspacePreview.services
import qs.theme

// A workspace as it looks below the bar: the wallpaper and its windows in their
// places. It keeps its proportions at any size.
ClippingRectangle {
    id: root

    required property var windows
    required property WorkspaceBackdrop backdrop
    property bool live: false
    readonly property real reduction: width / Math.max(1, backdrop.screenSize.width)
    // The bar's height at this size. The wallpaper continues behind the bar.
    readonly property real barHeight: backdrop.barHeight * reduction

    // Whether the wallpaper and every window are there in full, as far as they can be.
    function isComplete(): bool {
        // A file that is gone or unreadable never gets ready.
        const settled = detail.status === Image.Ready || detail.status === Image.Error;
        if (root.backdrop.image.toString() !== "" && !settled)
            return false;
        for (let index = 0; index < places.count; index++) {
            const picture = places.itemAt(index)?.children[0] as WindowPicture;
            if (!picture?.complete)
                return false;
        }
        return true;
    }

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
        id: detail
        source: root.backdrop.detailed ? root.backdrop.image : ""
        sourceSize: root.backdrop.screenSize
    }

    Repeater {
        id: places
        model: ScriptModel {
            values: root.windows
            objectProp: "address"
        }

        delegate: Item {
            id: place

            required property var modelData
            readonly property var style: PreviewService.windowStyle
            readonly property bool framed: !modelData.fullscreen && style.borderWidth > 0
            readonly property real rounding: modelData.fullscreen ? 0 : style.rounding * root.reduction

            x: modelData.x * root.width
            y: modelData.y * root.height
            width: modelData.width * root.width
            height: modelData.height * root.height

            WindowPicture {
                anchors.fill: parent
                address: place.modelData.address
                live: root.live
                pictured: place.modelData.pictured
                backdrop: root.backdrop.blurred
                backdropArea: root.backdrop.areaBehind(place.modelData)
                radius: place.rounding
            }
            Rectangle {
                visible: place.framed
                anchors.fill: parent
                anchors.margins: -border.width
                color: "transparent"
                radius: place.rounding + border.width
                border.width: place.style.borderWidth * root.reduction
                border.pixelAligned: false
                border.color: place.modelData.latest ? place.style.activeBorder : place.style.inactiveBorder
            }
        }
    }
}
