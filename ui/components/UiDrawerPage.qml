pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// Lays out one drawer as a header above a column of content that scrolls once
// the page reaches `maximumHeight`. The implicit height follows the content,
// so a drawer sized by it fits. The column keeps room around its children for
// focus rings, which the scroll clip would cut.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property real padding: UiMetrics.drawerPadding
    property real topPadding: padding
    property real bottomPadding: padding
    property real spacing: UiMetrics.gap
    property real headerSpacing: UiMetrics.gap
    property real maximumHeight: Number.POSITIVE_INFINITY
    property alias header: headerSlot.data
    // Wheel events over the header become `headerScrolled`.
    property bool headerScrolls: false
    default property alias content: column.data
    // The space inside the scroll area that focus rings need.
    readonly property int ringRoom: 6
    readonly property real chromeHeight: topPadding + headerSlot.height + headerSpacing + bottomPadding
    readonly property bool scrolling: column.implicitHeight > scroll.availableHeight + 1
    // Content that grows ahead of its drawer overflows for a frame until the
    // drawer catches up. The scroll bar shows only once overflow persists.
    property bool showsScrollBar: false
    readonly property alias contentWidth: column.width

    signal headerScrolled(var event)

    onScrollingChanged: {
        if (root.scrolling) {
            scrollDelay.restart();
        } else {
            scrollDelay.stop();
            root.showsScrollBar = false;
        }
    }
    Component.onCompleted: {
        if (root.scrolling)
            scrollDelay.start();
    }

    implicitWidth: 380
    // The column's ring room sits inside the paddings, not below them.
    implicitHeight: Math.min(maximumHeight, chromeHeight + column.implicitHeight - ringRoom * 2)

    Column {
        id: headerSlot
        objectName: "drawer-page-header"
        x: root.padding
        y: root.topPadding
        width: root.width - root.padding * 2

        // Qt on Wayland can report a mouse wheel as a touchpad.
        WheelHandler {
            enabled: root.headerScrolls
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => root.headerScrolled(event)
        }
    }

    Controls.ScrollView {
        id: scroll
        objectName: "drawer-page-scroll"
        x: root.padding - root.ringRoom
        y: headerSlot.y + headerSlot.height + root.headerSpacing - root.ringRoom
        width: root.width - x * 2
        height: Math.max(0, root.height - y - root.bottomPadding + root.ringRoom)
        contentWidth: availableWidth
        clip: root.scrolling
        Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff
        Controls.ScrollBar.vertical: UiScrollBar {
            objectName: "drawer-page-scrollbar"
            parent: root
            x: root.width - width - 6
            y: scroll.y
            height: scroll.height
            tokens: root.tokens
            visible: root.showsScrollBar
        }

        Column {
            id: column
            width: scroll.availableWidth - root.ringRoom * 2
            x: root.ringRoom
            topPadding: root.ringRoom
            bottomPadding: root.ringRoom
            spacing: root.spacing

            // Siblings shown, hidden or added slide into place.
            move: Transition {
                enabled: UiMetrics.animate

                UiNumberMotion {
                    properties: "y"
                    duration: UiMetrics.layoutDuration
                }
            }
        }
    }

    // The page has its final height while the drawer still eases to it, so
    // clipping without a need would cut what is fading out. The view's own
    // Flickable clips by default.
    Binding {
        target: scroll.contentItem
        property: "clip"
        value: root.scrolling
    }

    Timer {
        id: scrollDelay
        interval: 120
        onTriggered: root.showsScrollBar = root.scrolling
    }
}
