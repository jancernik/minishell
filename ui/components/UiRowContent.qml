pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// The shared layout of a row: a leading item, a title and detail, then a trailing part.
// `leading` replaces the default icon tile. The trailing part is the
// selection check, else `trailingItem`, else `trailingIcon` before the
// `trailing` text. `compact` is a single-line row with a bare icon, which
// shows selection through its fill only.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string title: ""
    property string detail: ""
    property string iconName: ""
    property string trailing: ""
    property string trailingIcon: ""
    property Component trailingItem: null
    property bool selected: false
    // Off for rows whose selection is an on state, such as toggle rows.
    property bool checkMark: true
    property bool tileActive: false
    property bool compact: false
    property Component leading: null
    readonly property Component effectiveLeading: {
        if (leading !== null)
            return leading;
        if (iconName === "")
            return null;
        return compact ? bareIcon : iconTile;
    }
    readonly property bool marked: checkMark && selected && !compact
    readonly property bool itemShown: !marked && trailingItem !== null
    readonly property bool labelShown: !marked && !itemShown && (trailing !== "" || trailingIcon !== "")

    implicitHeight: Math.max(compact ? 20 : UiMetrics.iconTileSize, labels.implicitHeight)
    implicitWidth: 260

    Component {
        id: iconTile
        UiIconTile {
            objectName: "row-icon-tile"
            tokens: root.tokens
            iconName: root.iconName
            active: root.tileActive
        }
    }

    Component {
        id: bareIcon
        UiIcon {
            objectName: "row-icon"
            tokens: root.tokens
            name: root.iconName
            iconSize: 16
            color: root.selected ? root.tokens.foreground : root.tokens.muted

            Behavior on color {
                enabled: UiMetrics.animate

                UiColorMotion {}
            }
        }
    }

    Loader {
        id: lead
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        active: root.effectiveLeading !== null
        sourceComponent: root.effectiveLeading
    }

    Item {
        id: suffix
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: {
            if (root.marked)
                return 20;
            if (root.itemShown)
                return trailItem.implicitWidth;
            return root.labelShown ? Math.max(20, tail.implicitWidth) : 0;
        }
        height: Math.max(22, trailItem.implicitHeight)

        Behavior on width {
            enabled: UiMetrics.animate

            UiNumberMotion {
                duration: UiMetrics.layoutDuration
            }
        }

        UiIcon {
            objectName: "row-selection"
            anchors.centerIn: parent
            tokens: root.tokens
            name: "check"
            iconSize: 18
            opacity: root.marked ? 1 : 0
            scale: root.marked ? 1 : 0.6
            visible: opacity > 0

            Behavior on opacity {
                enabled: UiMetrics.animate

                UiNumberMotion {}
            }
            Behavior on scale {
                enabled: UiMetrics.animate

                UiNumberMotion {}
            }
        }
        Loader {
            id: trailItem
            objectName: "row-trailing-item"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            active: root.itemShown
            sourceComponent: root.trailingItem
        }
        Row {
            id: tail
            objectName: "row-trailing"
            anchors.centerIn: parent
            spacing: 4
            opacity: root.labelShown ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                enabled: UiMetrics.animate

                UiNumberMotion {}
            }

            UiIcon {
                objectName: "row-trailing-icon"
                anchors.verticalCenter: parent.verticalCenter
                visible: root.trailingIcon !== ""
                tokens: root.tokens
                name: root.trailingIcon
                iconSize: 15
                color: root.tokens.muted
            }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.trailing !== ""
                tokens: root.tokens
                variant: "detail"
                wrapMode: Text.NoWrap
                text: root.trailing
            }
        }
    }

    Column {
        id: labels
        anchors.left: lead.active ? lead.right : parent.left
        anchors.leftMargin: lead.active ? 10 : 0
        anchors.right: suffix.left
        anchors.rightMargin: suffix.width ? UiMetrics.gap : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        UiText {
            width: parent.width
            tokens: root.tokens
            variant: root.compact ? "body" : "title"
            text: root.title
            color: root.compact && !root.selected ? root.tokens.muted : root.tokens.foreground
            font.weight: root.compact && !root.selected ? Font.Medium : Font.DemiBold

            Behavior on color {
                enabled: UiMetrics.animate

                UiColorMotion {}
            }
        }
        UiText {
            width: parent.width
            tokens: root.tokens
            variant: "detail"
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            text: root.detail
            visible: !root.compact && root.detail !== ""
        }
    }
}
