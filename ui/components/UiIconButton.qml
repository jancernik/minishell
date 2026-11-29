pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// An icon-only button. `compact` is for inline actions next to text, such as a reset button
// beside a row title. A changed `iconName` crossfades.
UiButton {
    id: root

    property string iconName: "close"
    property string accessibleLabel: ""
    property bool compact: false

    implicitWidth: compact ? 32 : UiMetrics.minimumTarget
    implicitHeight: compact ? 32 : UiMetrics.minimumTarget
    visualWidth: compact ? 24 : UiMetrics.buttonVisualHeight
    visualHeight: compact ? 24 : UiMetrics.buttonVisualHeight
    visualRadius: compact ? UiMetrics.iconRadius : UiMetrics.radius
    text: accessibleLabel
    padding: compact ? 4 : 7
    Accessible.name: accessibleLabel
    contentItem: UiStateIcon {
        tokens: root.tokens
        name: root.iconName
        color: {
            if (root.variant === "danger")
                return root.tokens.danger;
            if (root.variant === "primary")
                return root.tokens.inverse;
            return root.compact && !root.hovered && !root.checked ? root.tokens.muted : root.tokens.foreground;
        }
        iconSize: root.compact ? 15 : 19
    }
}
