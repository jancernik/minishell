pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// The wallpaper of one monitor for pictures of its workspaces. A small copy stays
// loaded, also blurred for what lies behind transparent windows. The copy at the
// screen's size is for the pictures to load while `detailed`.
Item {
    id: root

    required property url image
    required property size screenSize
    required property real barHeight
    property bool detailed: false
    readonly property size previewSize: Qt.size(640, Math.round(640 * screenSize.height / screenSize.width))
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
        blurEnabled: true
        blurMax: 16
        blur: 1
    }
}
