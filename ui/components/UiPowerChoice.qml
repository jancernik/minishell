pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A large tile for a power action. `destructive` draws it in the danger color.
Controls.Button {
    id: root

    property UiTokens tokens: UiPalette
    property string iconName: "power"
    property bool destructive: false
    readonly property color accent: destructive ? tokens.danger : tokens.foreground

    implicitWidth: 148
    implicitHeight: 94
    padding: 14
    opacity: enabled ? 1 : UiMetrics.disabledOpacity

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }
    Accessible.name: text

    background: UiTonalFill {
        tokens: root.tokens
        hovered: root.hovered
        danger: root.destructive
        radius: UiMetrics.cardRadius
    }

    UiFocusRing {
        objectName: "focus-ring"
        anchors.fill: parent
        anchors.margins: -4
        tokens: root.tokens
        targetRadius: UiMetrics.cardRadius
        visible: root.visualFocus
    }

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    contentItem: Column {
        spacing: UiMetrics.gap * 2
        UiIcon {
            tokens: root.tokens
            name: root.iconName
            iconSize: 21
            color: root.accent
        }
        UiText {
            tokens: root.tokens
            variant: "title"
            text: root.text
            color: root.accent
        }
    }
}
