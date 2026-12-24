pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// The fill behind rows and cards. `quiet` stays transparent at rest, and
// `danger` is a flat danger fill that ignores the wash.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property bool selected: false
    property bool hovered: false
    property bool quiet: false
    property bool danger: false
    property bool gradients: tokens.gradientEnabled
    property real radius: UiMetrics.radius
    readonly property bool washed: !danger && (!quiet || selected || hovered)
    readonly property bool gradientShown: washed && gradients
    // The start color, or the whole fill when there is no gradient.
    readonly property color color: {
        if (danger)
            return hovered ? tokens.dangerHover : tokens.dangerFill;
        return washed ? tokens.washStart(selected, hovered) : "transparent";
    }

    UiGradientFill {
        anchors.fill: parent
        visible: startColor.a > 0 || endColor.a > 0
        startColor: root.color
        endColor: root.gradientShown ? root.tokens.washEnd(root.selected, root.hovered) : root.color
        radius: root.radius

        Behavior on startColor {
            enabled: UiMetrics.animate

            UiColorMotion {}
        }
        Behavior on endColor {
            enabled: UiMetrics.animate

            UiColorMotion {}
        }
    }
}
