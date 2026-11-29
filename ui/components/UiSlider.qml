pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

Controls.Slider {
    id: root

    property UiTokens tokens: UiPalette

    from: 0
    to: 100
    stepSize: 1
    implicitHeight: 36
    implicitWidth: 220
    opacity: enabled ? 1 : UiMetrics.disabledOpacity
    // Dimmed as one surface, so the handle does not show the track through it.
    // Not while the focus ring shows: it draws outside the slider and a layer
    // would clip it.
    layer.enabled: opacity < 1 && !visualFocus

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    Accessible.name: "Level"

    // Values set from outside glide; dragging follows the pointer directly.
    Behavior on value {
        enabled: UiMetrics.animate && !root.pressed

        UiNumberMotion {
            id: valueMotion
        }
    }

    // A glide still running when the pointer grabs the handle would fight the drag.
    onPressedChanged: {
        if (pressed)
            valueMotion.stop();
    }

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    background: Rectangle {
        x: root.leftPadding
        y: (root.height - height) / 2
        width: root.availableWidth
        height: 8
        radius: 4
        color: root.tokens.rail

        // Ends under the handle's center, so the two read as one shape at
        // every level.
        Rectangle {
            width: root.visualPosition * (parent.width - root.handle.width) + root.handle.width / 2
            height: parent.height
            radius: parent.radius
            color: root.tokens.action
        }
    }

    handle: Rectangle {
        x: root.leftPadding + root.visualPosition * (root.availableWidth - width)
        y: (root.height - height) / 2
        implicitWidth: 14
        implicitHeight: 14
        radius: 7
        color: root.tokens.action

        UiFocusRing {
            objectName: "focus-ring"
            anchors.fill: parent
            anchors.margins: -4
            tokens: root.tokens
            targetRadius: parent.radius
            visible: root.visualFocus
        }
    }
}
