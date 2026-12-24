pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme

// A message for an empty, info or error state. It is centered by default, and
// `inline` puts the icon beside the text for banners.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string iconName: "error"
    property string title: ""
    property string detail: ""
    property bool isError: false
    property bool inline: false
    readonly property color accent: isError ? tokens.danger : tokens.foreground

    implicitWidth: 280
    implicitHeight: (inline ? row.implicitHeight : column.implicitHeight) + 32
    Accessible.role: isError ? Accessible.AlertMessage : Accessible.StaticText
    Accessible.name: title
    Accessible.description: detail

    UiTonalFill {
        anchors.fill: parent
        tokens: root.tokens
        radius: UiMetrics.cardRadius
        danger: root.isError
    }

    Column {
        id: column
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 16
        }
        visible: !root.inline
        spacing: UiMetrics.rowGap

        UiIconTile {
            anchors.horizontalCenter: parent.horizontalCenter
            tokens: root.tokens
            iconName: root.iconName
            iconColor: root.accent
        }
        UiText {
            width: parent.width
            tokens: root.tokens
            variant: "title"
            font.pixelSize: 13
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            color: root.accent
            text: root.title
        }
        UiText {
            width: parent.width
            tokens: root.tokens
            variant: "detail"
            horizontalAlignment: Text.AlignHCenter
            text: root.detail
            visible: text !== ""
        }
    }

    RowLayout {
        id: row
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 16
        }
        visible: root.inline
        spacing: 12

        UiIcon {
            Layout.alignment: Qt.AlignTop
            tokens: root.tokens
            name: root.iconName
            color: root.accent
            iconSize: 18
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            UiText {
                Layout.fillWidth: true
                tokens: root.tokens
                variant: "title"
                font.pixelSize: 13
                wrapMode: Text.Wrap
                color: root.accent
                text: root.title
            }
            UiText {
                Layout.fillWidth: true
                tokens: root.tokens
                variant: "detail"
                text: root.detail
                visible: text !== ""
            }
        }
    }
}
