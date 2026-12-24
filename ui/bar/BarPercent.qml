pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme

// Percentage label placed after a bar icon. It sits a step below the clock
// so it never competes with it. Tabular digits keep the width steady while
// the value changes, and the percent sign stays small and faint.
Item {
    id: root

    property int percent: 0
    property color color: UiPalette.quiet

    implicitWidth: digits.implicitWidth + 1 + sign.implicitWidth
    implicitHeight: digits.implicitHeight

    Behavior on color {
        enabled: !Config.applyingValues

        ColorAnimation {
            duration: 120
        }
    }

    Text {
        id: digits
        anchors.verticalCenter: parent.verticalCenter
        text: root.percent
        color: root.color
        font.family: Theme.fontFamily
        font.pixelSize: Math.max(Math.round(Theme.clockFontSize * 0.8), 9)
        font.weight: Font.Medium
        font.features: {
            "tnum": 1
        }
    }

    Text {
        id: sign
        x: digits.implicitWidth + 1
        anchors.baseline: digits.baseline
        text: "%"
        color: root.color
        opacity: 0.6
        font.family: Theme.fontFamily
        font.pixelSize: Math.max(Math.round(digits.font.pixelSize * 0.75), 7)
        font.weight: Font.Medium
    }
}
