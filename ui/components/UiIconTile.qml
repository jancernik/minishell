pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// The square tile behind a row's icon.
Rectangle {
    id: root

    property UiTokens tokens: UiPalette
    property string iconName: "device"
    // Shows an on state with the action fill and an inverse icon.
    property bool active: false
    property color iconColor: active ? tokens.inverse : tokens.foreground

    implicitWidth: UiMetrics.iconTileSize
    implicitHeight: UiMetrics.iconTileSize
    radius: UiMetrics.iconRadius
    color: active ? tokens.action : tokens.raised
    Accessible.ignored: true

    Behavior on color {
        enabled: UiMetrics.animate

        UiColorMotion {}
    }
    Behavior on iconColor {
        enabled: UiMetrics.animate

        UiColorMotion {}
    }

    UiIcon {
        anchors.centerIn: parent
        tokens: root.tokens
        name: root.iconName
        color: root.iconColor
        iconSize: 19
    }
}
