pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

Item {
    id: root

    property real percent: 0
    property real iconSize: 20
    property color color: UiPalette.foreground
    property bool animateIcon: UiMetrics.animate
    property real displayedPercent: Math.max(0, Math.min(100, percent))
    readonly property real strength: displayedPercent / 100
    readonly property real visualScale: 0.72 + 0.28 * strength

    implicitWidth: iconSize
    implicitHeight: iconSize
    Accessible.ignored: true

    Behavior on displayedPercent {
        enabled: root.animateIcon && root.visible
        UiNumberMotion {}
    }

    UiIcon {
        objectName: "brightness-glyph"
        anchors.centerIn: parent
        name: "brightness"
        iconSize: root.iconSize
        color: root.color
        scale: root.visualScale
    }
}
