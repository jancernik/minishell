pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// The keyboard focus ring. Anchor it to the focused shape with a negative
// margin of gap + border.width, so it floats outside the shape and shows on
// light and dark fills alike. Leave at least 6 px around focusable controls,
// and watch for clipping ancestors such as ScrollView content, which cut it.
Rectangle {
    id: root

    property UiTokens tokens: UiPalette
    property real targetRadius: UiMetrics.radius
    property real gap: 2
    property color ringColor: tokens.focus

    color: "transparent"
    border.color: root.ringColor
    border.width: 2
    radius: targetRadius + gap + border.width
}
