pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// A status row that opens to show content below it, such as a device's
// actions or a password field. One fill covers the row and the content. The
// content is indented to the row's text and hidden, so out of the tab order,
// once closed.
// With `group`, at most one row in the group is open. Without it, clicking
// toggles `expanded`. With `headerToggles` off, a click emits `activated` for
// the row's main action, and a chevron shown on hover or the menu key opens
// it.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string title: ""
    property string detail: ""
    property string iconName: "device"
    property string trailing: ""
    property string trailingIcon: ""
    property Component trailingItem: null
    property Component leading: null
    property bool expanded: false
    property bool compact: false
    property bool headerToggles: true
    // Off for a row without content, which then never opens.
    property bool expandable: true
    property bool chevron: expandable && !headerToggles
    // A UiExclusiveGroup. Typed QtObject because callers outside this module
    // see the qs.ui.components type, which qmllint does not match to this one.
    property QtObject group: null
    readonly property UiExclusiveGroup exclusive: group as UiExclusiveGroup
    readonly property bool open: expandable && (exclusive !== null ? exclusive.current === root : expanded)
    readonly property real contentInset: header.leftPadding + (compact ? 16 : UiMetrics.iconTileSize) + 10
    readonly property real openHeight: contentColumn.implicitHeight + header.padding
    property real revealHeight: open ? openHeight : 0
    default property alias content: contentColumn.data

    signal toggled
    signal activated

    function toggle(): void {
        if (!root.expandable)
            return;
        if (root.exclusive === null)
            root.expanded = !root.expanded;
        else if (root.open)
            root.exclusive.clear();
        else
            root.exclusive.select(root);
        root.toggled();
    }

    implicitWidth: 280
    implicitHeight: header.implicitHeight + revealHeight
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }

    Behavior on revealHeight {
        enabled: UiMetrics.animate

        UiNumberMotion {
            duration: UiMetrics.layoutDuration
        }
    }

    UiTonalFill {
        anchors.fill: parent
        tokens: root.tokens
        selected: root.open
        hovered: hover.hovered
    }

    HoverHandler {
        id: hover
        enabled: root.enabled
    }

    UiStatusRow {
        id: header
        objectName: "disclosure-header"
        width: parent.width
        tokens: root.tokens
        fillVisible: false
        title: root.title
        detail: root.detail
        iconName: root.iconName
        trailing: root.trailing
        trailingIcon: root.trailingIcon
        trailingItem: root.trailingItem
        leading: root.leading
        compact: root.compact
        rightPadding: root.chevron ? padding + chevronButton.visualWidth + UiMetrics.gap : padding
        // The row's own opacity would compound with the card's.
        opacity: 1
        Accessible.description: root.open ? root.detail + ", expanded" : root.detail
        onClicked: {
            if (root.headerToggles)
                root.toggle();
            else
                root.activated();
        }
        Keys.onMenuPressed: root.toggle()
    }

    UiIconButton {
        id: chevronButton
        objectName: "disclosure-chevron"
        visible: root.chevron
        anchors.right: header.right
        anchors.rightMargin: header.padding - (width - visualWidth) / 2
        anchors.verticalCenter: header.verticalCenter
        compact: true
        variant: "quiet"
        tokens: root.tokens
        iconName: "chevron"
        accessibleLabel: root.open ? "Hide options" : "Options"
        rotation: root.open ? 90 : 0
        opacity: hover.hovered || root.open || activeFocus ? 1 : 0
        onClicked: root.toggle()

        Behavior on rotation {
            enabled: UiMetrics.animate

            UiNumberMotion {
                duration: UiMetrics.layoutDuration
            }
        }
        Behavior on opacity {
            enabled: UiMetrics.animate

            UiNumberMotion {}
        }
    }

    Item {
        y: header.height
        width: parent.width
        height: root.revealHeight
        clip: true

        Column {
            id: contentColumn
            objectName: "disclosure-content"
            x: root.contentInset
            width: parent.width - x - header.padding
            spacing: UiMetrics.gap
            visible: root.open || parent.height > 0
            opacity: root.open ? 1 : 0

            Behavior on opacity {
                enabled: UiMetrics.animate

                UiNumberMotion {}
            }
        }
    }
}
