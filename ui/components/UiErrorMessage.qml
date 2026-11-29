pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// Danger icon and wrapping text, for a field's or a row's error.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property string text: ""

    implicitWidth: icon.width + 6 + label.implicitWidth
    implicitHeight: Math.max(icon.height, label.implicitHeight)
    Accessible.role: Accessible.StaticText
    Accessible.name: text

    FontMetrics {
        id: lineMetrics
        font: label.font
    }

    UiIcon {
        id: icon
        // Centered on the first line when the text wraps.
        y: Math.round((lineMetrics.height - height) / 2)
        tokens: root.tokens
        name: "error"
        iconSize: 14
        color: root.tokens.danger
    }

    UiText {
        id: label
        x: icon.width + 6
        width: Math.max(0, root.width - x)
        tokens: root.tokens
        variant: "detail"
        color: root.tokens.danger
        text: root.text
    }
}
