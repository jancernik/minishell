import QtQuick
import Quickshell

// A lock screen that needs nothing else from the shell, so that it also works when the rest
// of it does not. Its color and sizes are its own for the same reason.
Rectangle {
    id: root

    required property LockState lock

    color: "#26304f"

    Column {
        anchors.centerIn: parent
        spacing: 24

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "white"
            font.pixelSize: Math.round(root.height / 6)
            font.weight: Font.DemiBold
            text: Qt.formatTime(clock.date, "HH:mm")
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "white"
            opacity: 0.8
            font.pixelSize: 28
            text: Qt.formatDate(clock.date, "dddd, d MMMM")
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1
            height: 80

            Row {
                anchors.centerIn: parent
                spacing: 12
                opacity: root.lock.checking ? 0.5 : 1

                Repeater {
                    model: Math.min(root.lock.text.length, 32)

                    Rectangle {
                        width: 14
                        height: 14
                        radius: 7
                        color: "white"
                    }
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, root.width * 0.8)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: "white"
            font.pixelSize: 24
            text: root.lock.notice || (root.lock.capsLock ? "Caps Lock" : " ")
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }
}
