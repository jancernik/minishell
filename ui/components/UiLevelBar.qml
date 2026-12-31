pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// A level as a thick bar whose filled part is the value. The icon and the number
// lie inside it, drawn once for each part, so both stay readable where the edge
// of the fill crosses them. The icon is a button. After a drag the bar keeps the
// dragged value for `settleTime`, while the device reports the change back.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property real value: 0
    property string iconName: ""
    // Accessible name of the icon button, for example "Mute output".
    property string iconLabel: ""
    property string accessibleName: ""
    property bool muted: false
    // Off while the bar is out of sight, so it does not sweep from an old value.
    property bool animated: true
    property int settleTime: 400
    readonly property alias pressed: slider.pressed
    readonly property bool _animate: animated && UiMetrics.animate

    signal moved(real value)
    signal iconClicked

    implicitWidth: 280
    implicitHeight: UiMetrics.minimumTarget

    component Content: Item {
        id: content

        property color ink

        UiStateIcon {
            x: 13
            anchors.verticalCenter: parent.verticalCenter
            tokens: root.tokens
            name: root.iconName
            iconSize: 18
            color: content.ink
            animateGlyph: root._animate
        }
        UiText {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            tokens: root.tokens
            variant: "value"
            font.pixelSize: 13
            color: content.ink
            text: String(Math.round(slider.pressed || settle.running ? slider.value : root.value))
        }
    }

    Controls.Slider {
        id: slider
        objectName: "level-slider"
        anchors.fill: parent
        padding: 0
        from: 0
        to: 100
        stepSize: 1
        focusPolicy: Qt.NoFocus
        Accessible.name: root.accessibleName
        onMoved: root.moved(value)
        onPressedChanged: {
            if (!pressed)
                settle.restart();
        }
        handle: Item {}

        UiPointerCursor {}

        background: Item {
            Rectangle {
                anchors.fill: parent
                radius: UiMetrics.cardRadius
                color: root.tokens.raised
            }
            Content {
                anchors.fill: parent
                ink: root.muted ? root.tokens.quiet : root.tokens.foreground
            }
            Item {
                id: fill
                objectName: "level-fill"
                // Never narrower than its own corners.
                readonly property real reach: Math.max(2 * UiMetrics.cardRadius, slider.visualPosition * parent.width)
                width: slider.value > 0 ? reach : 0
                height: parent.height
                clip: true

                Behavior on width {
                    enabled: root._animate && !slider.pressed

                    UiNumberMotion {}
                }

                Rectangle {
                    anchors.fill: parent
                    radius: UiMetrics.cardRadius
                    color: root.muted ? root.tokens.line : root.tokens.action

                    Behavior on color {
                        enabled: root._animate

                        UiColorMotion {}
                    }
                }
                Content {
                    width: root.width
                    height: root.height
                    ink: root.muted ? root.tokens.foreground : root.tokens.inverse
                }
            }
        }
    }

    Controls.AbstractButton {
        objectName: "level-icon"
        width: UiMetrics.minimumTarget
        height: parent.height
        focusPolicy: Qt.NoFocus
        Accessible.name: root.iconLabel
        onClicked: root.iconClicked()

        UiPointerCursor {}
    }

    Timer {
        id: settle
        interval: root.settleTime
    }

    Binding {
        target: slider
        property: "value"
        value: root.value
        when: !slider.pressed && !settle.running
        restoreMode: Binding.RestoreNone
    }
}
