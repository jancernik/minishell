pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

Item {
    id: root

    property string label: ""
    property string detail: ""
    property bool active: false
    property bool acceptsTap: true

    signal triggered

    implicitWidth: 150
    implicitHeight: detail ? 48 : 34

    Rectangle {
        anchors.fill: parent
        radius: 9
        color: {
            const alpha = root.active ? 0.14 : hover.hovered ? 0.09 : 0.045;
            return Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, alpha);
        }
        border {
            width: 1
            color: Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, root.active ? 0.35 : 0.12)
        }
    }

    Column {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            margins: 11
        }
        spacing: 2

        Text {
            width: parent.width
            text: root.label
            color: Theme.foreground
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        Text {
            width: parent.width
            visible: root.detail !== ""
            text: root.detail
            color: Theme.foreground
            opacity: 0.48
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: 10
        }
    }

    HoverHandler {
        id: hover

        enabled: root.acceptsTap
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        enabled: root.acceptsTap
        onTapped: root.triggered()
    }
}
