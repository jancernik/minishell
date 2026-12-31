pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.debug
import qs.services
import qs.theme
import qs.ui.components

// Sample OSD requests on the panel's monitor. Output and Input step through
// sample device names, so repeated presses exercise the cycle scroll.
Item {
    id: root

    property int outputIndex: 0
    property int inputIndex: 0
    readonly property var outputDevices: ["Built-in speakers", "USB headset", "Display speakers"]
    readonly property var inputDevices: ["USB microphone", "Laptop microphone", "Webcam microphone"]

    function showLevel(kind: string, label: string, value: int): void {
        OsdService.showLevel({
            key: kind,
            label,
            iconName: kind,
            value,
            audioSource: kind === "volume" ? false : null
        }, DebugState.monitor);
    }

    function showDevice(output: bool): void {
        const devices = output ? root.outputDevices : root.inputDevices;
        const index = output ? root.outputIndex : root.inputIndex;
        const group = output ? "audio-output" : "audio-input";
        const shown = OsdService.showMessage({
            key: group,
            cycleGroup: group,
            text: devices[index % devices.length],
            iconName: output ? "speaker" : "mic"
        }, DebugState.monitor);
        if (shown && output)
            root.outputIndex++;
        else if (shown)
            root.inputIndex++;
    }

    implicitWidth: 320
    implicitHeight: UiMetrics.rowMinHeight

    RowLayout {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: UiMetrics.rowPadding - 4
            rightMargin: UiMetrics.rowPadding - 4
        }
        spacing: 4

        UiButton {
            Layout.fillWidth: true
            text: "Volume"
            onClicked: root.showLevel("volume", "Volume", 62)
        }
        UiButton {
            Layout.fillWidth: true
            text: "Brightness"
            onClicked: root.showLevel("brightness", "Brightness", 72)
        }
        UiButton {
            Layout.fillWidth: true
            text: "Output"
            onClicked: root.showDevice(true)
        }
        UiButton {
            Layout.fillWidth: true
            text: "Input"
            onClicked: root.showDevice(false)
        }
    }
}
