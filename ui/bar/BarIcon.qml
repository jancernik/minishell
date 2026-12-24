pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import qs.ui.components

// Fixed slot for one bar indicator: an icon from IconGlyphs.js, dimmed while
// its feature is off, tinted while it needs attention and muted while the
// drawer shows another indicator's pane, with an optional percentage. The
// icon slot has a fixed width so the icon never shifts; the percentage slides
// in and out beside it. The padding is part of the slot, so neighbouring slots
// meet without gaps for the pointer. An indicator with a `paneId` opens that
// drawer pane and reports clicks as `activated`, with whether a touchscreen
// tapped. `StatusIcons` decides what pointing does.
Item {
    id: root

    property string name: ""
    property bool dimmed: false
    property bool attention: false
    property int percent: 0
    // Whether this indicator has a percentage at all, for the hover reveal.
    property bool hasPercent: false
    property bool percentVisible: false
    // Shared with the other indicators, so only one hover reveal shows at a time.
    property UiExclusiveGroup revealGroup: null
    property string paneId: ""
    // The pane the open drawer shows, or empty while it is closed.
    property string shownPaneId: ""
    property real leadingPadding: 2
    property real trailingPadding: 2
    readonly property real iconCenter: leadingPadding + 10
    readonly property bool revealEnabled: hasPercent && revealGroup !== null && Theme.percentageOnHover
    readonly property bool percentShown: percentVisible || revealEnabled && revealGroup?.current === root
    readonly property bool receded: shownPaneId !== "" && shownPaneId !== paneId
    readonly property color tint: attention ? UiPalette.attention : receded ? UiPalette.quiet : UiPalette.foreground

    // The trailing space separates a percentage from the next indicator.
    implicitWidth: leadingPadding + (percentShown ? 21 + percentText.implicitWidth + 5 : 20) + trailingPadding
    implicitHeight: Theme.barHeight
    clip: true

    Behavior on implicitWidth {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }

    signal activated(bool touch)

    UiPointerCursor {
        enabled: root.paneId !== ""
    }

    TapHandler {
        enabled: root.paneId !== ""
        onTapped: eventPoint => root.activated(eventPoint.device.type === PointerDevice.TouchScreen)
    }

    UiStateIcon {
        x: root.leadingPadding + (20 - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        name: root.name
        color: root.tint
        iconSize: Theme.clockFontSize
        opacity: root.dimmed ? 0.4 : 1

        Behavior on opacity {
            enabled: !Config.applyingValues

            NumberAnimation {
                duration: 120
            }
        }
        Behavior on color {
            enabled: !Config.applyingValues

            ColorAnimation {
                duration: 120
            }
        }
    }

    BarPercent {
        id: percentText
        x: root.leadingPadding + 21
        anchors.verticalCenter: parent.verticalCenter
        percent: root.percent
        color: root.attention ? UiPalette.attention : UiPalette.quiet
        opacity: root.percentShown ? 1 : 0

        Behavior on opacity {
            enabled: UiMetrics.animate

            UiNumberMotion {}
        }
    }
}
