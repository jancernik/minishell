pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.modules.workspacePreview.services
import "services/WallpaperLogic.js" as WallpaperLogic

// The wallpaper of one monitor for pictures of its workspaces. A small copy stays
// loaded, also blurred for what lies behind transparent windows. The copy at the
// screen's size is for the pictures to load while `detailed`.
Item {
    id: root

    required property url image
    required property size screenSize
    required property real barHeight
    property bool detailed: false
    readonly property size previewSize: {
        const size = WallpaperLogic.copySize(640, root.screenSize.width, root.screenSize.height);
        return Qt.size(size.width, size.height);
    }
    readonly property var style: PreviewService.windowStyle
    // Hyprland's blur at this size, in the units of MultiEffect. Both factors are
    // measured against the real blur of a window.
    readonly property int blurReach: Math.round(style.blur * previewSize.width / screenSize.width * 5.6)
    readonly property real blurContrast: (style.contrast - 1) * 0.55
    readonly property Item blurred: small.status === Image.Ready ? blur : null

    // The part of `blurred` behind a window placed as HyprlandLogic.windows() does.
    function areaBehind(window: var): rect {
        const scale = root.previewSize.width / root.screenSize.width;
        const bar = root.barHeight * scale;
        const width = root.previewSize.width;
        const height = root.previewSize.height - bar;
        return Qt.rect(window.x * width, bar + window.y * height, window.width * width, window.height * height);
    }

    visible: false
    width: previewSize.width
    height: previewSize.height

    Image {
        id: small
        anchors.fill: parent
        source: root.image
        sourceSize: root.previewSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    MultiEffect {
        id: blur
        anchors.fill: parent
        source: small
        autoPaddingEnabled: false
        blurEnabled: root.blurReach > 0
        blurMax: Math.max(2, Math.min(64, root.blurReach))
        blur: 1
        contrast: root.blurContrast
    }
}
