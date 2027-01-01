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
    property bool open: false
    property bool capsLock: false
    readonly property string notice: LockLogic.notice(password)
    // When a face was right while a password was being typed, or 0.
    property double _recognized: 0

    signal opened

    function type(text: string): void {
        if (text === root.text)
            return;
        // Comes first, because the first key of a password also calls the face check.
        root.touch();
        root.text = text;
        password.forget();
    }

    // Clears what was typed, and without that ends a question of the login rules.
    function cancel(): void {
        if (root.text === "")
            password.cancel();
        else
            root.type("");
    }

    // Any sign of somebody at the computer.
    function touch(): void {
        face.notice(false);
    }

    function enter(): void {
        if (LockLogic.stillRecognized(root._recognized, Date.now())) {
            root._open();
        } else if (root.text === "" && password.prompt === "") {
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
        onEnabledChanged: {
            if (!enabled)
                root._recognized = 0;
        }
        // Opening by itself would send the rest of a password to the window below.
        onAccepted: {
            if (root.text === "")
                root._open();
            else
                root._recognized = Date.now();
        }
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
