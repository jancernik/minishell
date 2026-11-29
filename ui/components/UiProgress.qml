pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// A progress bar, or a moving indeterminate one with `indeterminate`.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property real value: 0
    property real maximum: 100
    property bool slim: false
    property bool indeterminate: false
    property string label: "Progress"
    // Off where a value should land at once, such as a readout that just appeared.
    property bool animated: true
    readonly property bool animate: indeterminate && UiMetrics.animate
    readonly property real fraction: Math.max(0, Math.min(1, value / Math.max(1, maximum)))

    implicitWidth: 200
    implicitHeight: slim ? 5 : 8
    Accessible.role: Accessible.ProgressBar
    Accessible.name: label
    Accessible.description: indeterminate ? "In progress" : Math.round(fraction * 100) + "%"

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.tokens.rail
        clip: true

        Rectangle {
            width: parent.width * (root.indeterminate ? 0.34 : root.fraction)
            height: parent.height
            radius: height / 2
            color: root.tokens.action
            x: root.indeterminate ? (parent.width - width) * (root.animate ? root.motionPosition : 0.5) : 0

            // A single short ease at the slider's rate, so rapid changes such
            // as a volume knob track closely.
            Behavior on width {
                enabled: UiMetrics.animate && root.animated && !root.indeterminate

                UiNumberMotion {}
            }
        }
    }

    property real motionPosition: 0
    SequentialAnimation on motionPosition {
        loops: Animation.Infinite
        running: root.animate
        NumberAnimation {
            from: 0
            to: 1
            duration: 1100
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            from: 1
            to: 0
            duration: 1100
            easing.type: Easing.InOutSine
        }
    }
}
