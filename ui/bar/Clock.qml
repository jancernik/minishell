pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.theme
import qs.ui.components

// The bar clock. A click or tap emits `activated`. The indicator sits right
// of the time, so the time stays centered.
Text {
    id: root

    property bool indicator: false
    property bool interactive: true

    signal activated(bool touch)

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    leftPadding: 10
    rightPadding: 10
    text: Qt.formatDateTime(clock.date, Theme.clockFormat)
    color: Theme.foreground
    font.family: Theme.fontFamily
    font.pixelSize: Theme.clockFontSize
    font.weight: Theme.clockFontWeight
    verticalAlignment: Text.AlignVCenter

    UiPointerCursor {
        enabled: root.interactive
    }

    TapHandler {
        enabled: root.interactive
        onTapped: eventPoint => root.activated(eventPoint.device.type === PointerDevice.TouchScreen)
    }

    UiIcon {
        x: root.width - root.rightPadding + 4
        anchors.verticalCenter: parent.verticalCenter
        name: "bell"
        iconSize: Math.round(root.font.pixelSize * 0.8)
        color: root.color
        opacity: root.indicator ? 1 : 0
        scale: root.indicator ? 1 : 0.6
        visible: opacity > 0

        Behavior on opacity {
            enabled: UiMetrics.animate

            UiNumberMotion {}
        }
        Behavior on scale {
            enabled: UiMetrics.animate

            UiNumberMotion {}
        }

        UiPointerCursor {}

        TapHandler {
            onTapped: eventPoint => root.activated(eventPoint.device.type === PointerDevice.TouchScreen)
        }
    }
}
