pragma ComponentBehavior: Bound

import QtQuick
import qs.liquid
import qs.theme

LiquidShape {
    id: root

    width: 220
    height: 140
    radius: Theme.surfaceRadius
    acceptsInput: true
    deformScale: Theme.liquidDeformScale
    maxStretch: Theme.liquidMaxStretch
    stiffness: Theme.liquidStiffness
    damping: Theme.liquidDamping
    deformContent: false

    Rectangle {
        anchors {
            fill: parent
            margins: 14
        }
        radius: 12
        color: "transparent"
        border {
            width: 1
            color: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, 0.1)
        }

        Rectangle {
            anchors.centerIn: parent
            width: 28
            height: 1
            color: Theme.foreground
            opacity: 0.18
        }

        Rectangle {
            anchors.centerIn: parent
            width: 1
            height: 28
            color: Theme.foreground
            opacity: 0.18
        }
    }

    Column {
        anchors {
            left: parent.left
            top: parent.top
            margins: 24
        }
        spacing: 3

        Text {
            text: "FIELD PROBE"
            color: Theme.foreground
            font.family: Theme.fontFamily
            font.pixelSize: 11
            font.weight: Font.Bold
            font.letterSpacing: 1.1
        }

        Text {
            text: dragArea.drag.active ? "tracking motion" : "drag into another surface"
            color: Theme.foreground
            opacity: 0.48
            font.family: Theme.fontFamily
            font.pixelSize: 10
        }
    }

    Text {
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 22
        }
        text: "Δ " + Math.round((Math.abs(root.m00 - 1) + Math.abs(root.m11 - 1)) * 1000) / 1000
        color: Theme.foreground
        opacity: 0.38
        font.family: Theme.fontFamily
        font.pixelSize: 10
    }

    MouseArea {
        id: dragArea

        anchors.fill: parent
        cursorShape: dragArea.drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        drag.target: root
        drag.minimumX: -root.width / 3
        drag.maximumX: (root.parent ? root.parent.width : 0) - root.width * 2 / 3
        drag.minimumY: -root.height / 3
        drag.maximumY: (root.parent ? root.parent.height : 0) - root.height * 2 / 3
    }
}
