import QtQuick
import Quickshell
import Quickshell.Services.Pam
import "LockLogic.js" as LockLogic

// Checks the face with howdy, beside the password and never instead of it. The camera runs
// only after somebody came back to the computer.
Scope {
    id: root

    property bool enabled: false
    // Whether a password is being typed, which takes precedence over starting the camera.
    property bool typed: false
    readonly property bool looking: pam.active
    // Only the password opens this lock from now on.
    readonly property bool exhausted: root._refused >= LockLogic.faceAttempts
    property int _refused: 0
    property bool _checked: false
    property double _lastInput: Date.now()

    signal accepted

    onEnabledChanged: {
        if (!enabled)
            root.stop();
    }

    // Somebody touched the computer, or with `asked` wants to be looked at now.
    function notice(asked: bool): void {
        const now = Date.now();
        const state = {
            enabled: root.enabled,
            looking: root.looking,
            refused: root._refused,
            typed: root.typed,
            checked: root._checked,
            lastInput: root._lastInput
        };
        root._lastInput = now;
        if (!LockLogic.startsFaceCheck(state, now, asked))
            return;
        root._checked = true;
        pam.start();
    }

    function stop(): void {
        pam.abort();
    }

    PamContext {
        id: pam

        configDirectory: Quickshell.shellDir + "/modules/lock/pam"
        config: "face"
        // A face check has nothing to ask.
        onPamMessage: {
            if (pam.responseRequired)
                pam.abort();
        }
        onCompleted: result => {
            root._lastInput = Date.now();
            if (result === PamResult.Success)
                root.accepted();
            else if (result !== PamResult.Error)
                // An error is a closed lid or a camera that is missing, and no face.
                root._refused++;
        }
    }

    Timer {
        interval: 20000
        running: root.looking
        onTriggered: {
            pam.abort();
            root._refused++;
        }
    }
}
