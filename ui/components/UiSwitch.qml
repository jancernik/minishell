pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A switch without a visible label. `text` is only its accessible name, so
// place it in a UiControlRow for a label.
Controls.Switch {
    id: root

    property UiTokens tokens: UiPalette

    implicitWidth: 48
    implicitHeight: UiMetrics.minimumTarget
    padding: 0
    spacing: 0
    opacity: enabled ? 1 : UiMetrics.disabledOpacity
    // Dimmed as one surface, so overlapping parts do not show through each other.
    layer.enabled: opacity < 1

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    Accessible.name: text

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    indicator: Rectangle {
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        width: 42
        height: 25
        radius: height / 2
        color: root.checked ? root.tokens.action : root.tokens.rail

        UiFocusRing {
            objectName: "focus-ring"
            anchors.fill: parent
            anchors.margins: -4
            tokens: root.tokens
            targetRadius: parent.radius
            visible: root.visualFocus
        }

        Behavior on color {
            enabled: UiMetrics.animate
            UiColorMotion {}
        }

        Rectangle {
            x: root.checked ? 22 : 5
            y: 5
            width: 15
            height: 15
            radius: height / 2
            color: root.checked ? root.tokens.inverse : root.tokens.foreground

            Behavior on x {
                enabled: UiMetrics.animate
                UiNumberMotion {}
            }
            Behavior on color {
                enabled: UiMetrics.animate
                UiColorMotion {}
            }
        }
    }

    contentItem: Item {}
}
