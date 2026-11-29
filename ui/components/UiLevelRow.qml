pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme

// A level: an optional icon button, an optional label, a slider and the value.
// `muted` checks the icon button and dims the slider without disabling it, so
// the level can still be set while muted. The value column fits the widest
// value, so it never shifts the slider. After a drag the slider keeps the
// dragged value for `settleTime`, while the device reports the change back.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property string iconName: ""
    // Accessible name of the icon button, for example "Mute output".
    property string iconLabel: ""
    property string label: ""
    property real labelWidth: 56
    // Insets for rows inside a card.
    property real leftPadding: 0
    property real rightPadding: 0
    property bool muted: false
    property var formatValue: number => Math.round(number) + "%"
    property string accessibleName: label
    property int settleTime: 400
    readonly property real shownValue: slider.value

    signal moved(real value)
    signal iconClicked

    implicitWidth: 280
    implicitHeight: UiMetrics.minimumTarget

    TextMetrics {
        id: widest
        font: valueText.font
        text: root.formatValue(Math.abs(root.to) >= Math.abs(root.from) ? root.to : root.from)
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.leftPadding
        anchors.rightMargin: root.rightPadding
        spacing: 6

        UiIconButton {
            objectName: "level-icon"
            visible: root.iconName !== ""
            tokens: root.tokens
            variant: "quiet"
            iconName: root.iconName
            accessibleLabel: root.iconLabel
            checked: root.muted
            onClicked: root.iconClicked()
        }

        UiText {
            objectName: "level-label"
            Layout.preferredWidth: root.labelWidth
            Layout.leftMargin: root.iconName === "" ? 6 : 0
            visible: root.label !== ""
            tokens: root.tokens
            font.weight: Font.Medium
            color: root.tokens.muted
            text: root.label
        }

        UiSlider {
            id: slider
            objectName: "level-slider"
            Layout.fillWidth: true
            tokens: root.tokens
            from: root.from
            to: root.to
            stepSize: root.stepSize
            opacity: root.enabled && !root.muted ? 1 : UiMetrics.disabledOpacity
            Accessible.name: root.accessibleName
            onMoved: root.moved(value)
            onPressedChanged: {
                if (!pressed)
                    settle.restart();
            }
        }

        UiText {
            id: valueText
            objectName: "level-value"
            Layout.preferredWidth: Math.ceil(widest.advanceWidth)
            tokens: root.tokens
            variant: "value"
            horizontalAlignment: Text.AlignRight
            color: root.muted ? root.tokens.quiet : root.tokens.foreground
            text: root.formatValue(slider.value)

            Behavior on color {
                enabled: UiMetrics.animate

                UiColorMotion {}
            }
        }
    }

    Timer {
        id: settle
        interval: root.settleTime
    }

    // The slider keeps its own value while dragged and for `settleTime` after.
    // Otherwise it follows `value`.
    Binding {
        target: slider
        property: "value"
        value: root.value
        when: !slider.pressed && !settle.running
        // An inactive binding leaves the control's own value in place.
        restoreMode: Binding.RestoreNone
    }
}
