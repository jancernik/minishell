import QtQuick
import Quickshell
import Quickshell.Io
import "LockLogic.js" as LockLogic

// What every monitor's lock screen shows and types into. The password and the face are
// checked side by side, and the first one that is right opens the lock.
Scope {
    id: root

    property alias faceEnabled: face.enabled
    // The password typed so far, shared by the monitors.
    property string text: ""
    readonly property bool checking: password.checking
    readonly property bool looking: face.looking
    readonly property bool faceExhausted: face.exhausted
    // The face was right, and the lock opens once typing pauses.
    property bool recognized: false
    property bool open: false
    property bool capsLock: false
    readonly property string notice: LockLogic.notice(password)

    signal opened

    function type(text: string): void {
        if (text === root.text)
            return;
        // Comes first, because the first key of a password also calls the face check.
        root.touch();
        root.text = text;
        password.forget();
        if (root.recognized)
            pause.restart();
    }

    // Any sign of somebody at the computer.
    function touch(): void {
        face.notice(false);
    }

    function enter(): void {
        if (root.recognized) {
            root._open();
        } else if (root.text === "") {
            face.notice(true);
        } else {
            const text = root.text;
            root.text = "";
            password.submit(text);
        }
    }

    function readCapsLock(): void {
        devices.running = true;
    }

    function _open(): void {
        if (root.open)
            return;
        root.open = true;
        root.text = "";
        face.stop();
        root.opened();
    }

    PasswordCheck {
        id: password

        onAccepted: root._open()
    }

    FaceCheck {
        id: face

        typed: root.text !== ""
        onAccepted: {
            root.recognized = true;
            if (root.text === "")
                root._open();
            else
                pause.restart();
        }
    }

    Timer {
        id: pause

        interval: LockLogic.typingPause
        onTriggered: root._open()
    }

    // Opening a laptop's lid wakes it, and nothing else tells of that.
    Timer {
        property double last: Date.now()

        interval: 2000
        repeat: true
        running: root.faceEnabled
        onRunningChanged: last = Date.now()
        onTriggered: {
            const now = Date.now();
            if (now - last > LockLogic.sleepGap)
                root.touch();
            last = now;
        }
    }

    Process {
        id: devices

        command: ["hyprctl", "devices", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.capsLock = LockLogic.capsLock(text)
        }
    }
}
