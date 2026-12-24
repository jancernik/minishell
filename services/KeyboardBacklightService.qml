pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "ControlsLogic.js" as ControlsLogic

// The keyboard backlight is read from its sysfs LED and set through UPower,
// which needs no root. Hardware keys change the LED without telling UPower or
// raising a file event, so the level is polled; a change not requested here
// shows the OSD.
Singleton {
    id: root

    property string device: ""
    property int maximum: 0
    property int level: -1
    // Levels written here and not read back yet, oldest first.
    property var requested: []
    property int queued: -1
    readonly property bool available: maximum > 0 && level >= 0

    function initialize(): void {
        deviceQuery.running = true;
    }

    // Sets a step; a step still queued is replaced, so a drag writes at most
    // one level behind the running write.
    function set(value: int): bool {
        if (!root.available || !Number.isInteger(value) || value < 0 || value > root.maximum)
            return false;
        root.level = value;
        root.queued = value;
        requestExpiry.restart();
        root.flush();
        return true;
    }

    function flush(): void {
        if (setProcess.running || root.queued < 0)
            return;
        root.requested = root.requested.concat([root.queued]);
        const target = ["--dest", "org.freedesktop.UPower", "--object-path", "/org/freedesktop/UPower/KbdBacklight"];
        const method = ["--method", "org.freedesktop.UPower.KbdBacklight.SetBrightness", String(root.queued)];
        setProcess.command = ["gdbus", "call", "--system"].concat(target, method);
        root.queued = -1;
        setProcess.running = true;
    }

    function report(value: int): void {
        if (value < 0 || value > root.maximum)
            return;
        const index = root.requested.indexOf(value);
        if (index >= 0) {
            root.requested = root.requested.slice(index + 1);
            if (root.requested.length === 0 && root.queued < 0)
                root.level = value;
            return;
        }
        if (value === root.level || root.requested.length > 0 || root.queued >= 0)
            return;
        const first = root.level < 0;
        root.level = value;
        if (first)
            return;
        OsdService.showLevel({
            key: "keyboard",
            label: "Keyboard",
            iconName: "keyboard",
            value: value / root.maximum * 100,
            valueText: ControlsLogic.keyboardStep(value, root.maximum)
        });
    }

    Process {
        id: deviceQuery
        command: ["sh", "-c", "ls -d /sys/class/leds/*kbd_backlight* 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: root.device = text.trim().split("\n")[0]
        }
    }

    FileView {
        id: maximumFile
        path: root.device === "" ? "" : root.device + "/max_brightness"
        printErrors: false
        onTextChanged: root.maximum = Math.max(0, ControlsLogic.keyboardValue(text()))
    }

    FileView {
        id: levelFile
        path: root.maximum > 0 ? root.device + "/brightness" : ""
        printErrors: false
        onTextChanged: root.report(ControlsLogic.keyboardValue(text()))
    }

    Timer {
        interval: 200
        running: root.maximum > 0
        repeat: true
        onTriggered: levelFile.reload()
    }

    // A level that reads back differently stops counting as requested.
    Timer {
        id: requestExpiry
        interval: 2000
        onTriggered: root.requested = []
    }

    Process {
        id: setProcess
    }

    Connections {
        target: setProcess
        function onExited(): void {
            Qt.callLater(root.flush);
        }
    }
}
