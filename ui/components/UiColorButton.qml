pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme
import "ColorFormat.js" as ColorFormat

// Opens a color editor. `text` is the accessible label, and the button shows
// the swatch and its hex value. `active` marks the button whose editor is open.
Controls.Button {
    id: root

    property UiTokens tokens: UiPalette
    property color color: "#000000"
    property bool active: false
    readonly property string hex: ColorFormat.format(color).toUpperCase()

    implicitHeight: UiMetrics.minimumTarget
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    leftPadding: 4
    rightPadding: 10
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    Accessible.name: (text !== "" ? text + ", " : "") + hex

    background: Rectangle {
        id: frame
        y: (root.height - height) / 2
        width: root.width
        height: UiMetrics.buttonVisualHeight
        radius: UiMetrics.radius
        color: root.active || root.hovered ? root.tokens.hover : root.tokens.raised
    }

    UiFocusRing {
        objectName: "focus-ring"
        x: frame.x - 4
        y: frame.y - 4
        width: frame.width + 8
        height: frame.height + 8
        tokens: root.tokens
        targetRadius: UiMetrics.radius
        visible: root.visualFocus
    }

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    contentItem: Row {
        spacing: 8

        UiColorSwatch {
            anchors.verticalCenter: parent.verticalCenter
            color: root.color
        }
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            tokens: root.tokens
            variant: "value"
            text: root.hex
        }
    }
}
