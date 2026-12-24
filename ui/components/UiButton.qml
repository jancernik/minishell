pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A button in one of four variants: normal, primary, quiet or danger. The
// visual shape sits centered in a larger pointer target. Checkable normal and
// quiet buttons take the hover fill while checked, for example a mute button.
Controls.Button {
    id: root

    property UiTokens tokens: UiPalette
    property string variant: "normal"
    property bool busy: false
    property bool available: true
    property real visualWidth: width
    property real visualHeight: UiMetrics.buttonVisualHeight
    property real visualRadius: UiMetrics.radius

    implicitHeight: UiMetrics.minimumTarget
    implicitWidth: Math.max(UiMetrics.minimumTarget, labelWidth.advanceWidth + 24)
    enabled: available && !busy
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    padding: 8
    font.family: Theme.fontFamily
    font.pixelSize: 13
    font.weight: Font.DemiBold
    Accessible.name: text
    Accessible.description: busy ? "Working" : ""

    TextMetrics {
        id: labelWidth
        font: root.font
        text: root.busy ? "Working…" : root.text
    }

    background: Rectangle {
        id: frame
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        width: root.visualWidth
        height: root.visualHeight
        radius: root.visualRadius
        color: {
            if (root.variant === "primary")
                return root.tokens.action;
            if (root.variant === "danger")
                return root.hovered ? root.tokens.dangerHover : root.tokens.dangerFill;
            if (root.hovered || root.checked)
                return root.tokens.hover;
            return root.variant === "quiet" ? "transparent" : root.tokens.raised;
        }

        Behavior on color {
            enabled: UiMetrics.animate

            UiColorMotion {}
        }
    }

    UiFocusRing {
        objectName: "focus-ring"
        x: frame.x - 4
        y: frame.y - 4
        width: frame.width + 8
        height: frame.height + 8
        tokens: root.tokens
        targetRadius: root.visualRadius
        visible: root.visualFocus
    }

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    contentItem: UiText {
        tokens: root.tokens
        text: root.busy ? "Working…" : root.text
        color: {
            if (root.variant === "primary")
                return root.tokens.inverse;
            return root.variant === "danger" ? root.tokens.danger : root.tokens.foreground;
        }
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font: root.font
    }
}
