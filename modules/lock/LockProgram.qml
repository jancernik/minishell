pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The lock screen as a program. It starts locked and ends once it is opened. lock.sh starts
// another one when it ends in any other way.
Scope {
    id: root

    readonly property string script: Quickshell.shellDir + "/modules/lock/lock.sh"
    // Set after a lock has failed.
    readonly property bool safe: String(Quickshell.env("MINISHELL_LOCK_SAFE") ?? "") === "1"

    LockState {
        id: lockState

        faceEnabled: (settings.item as LockSettings)?.face ?? false
        onOpened: end.start()
    }

    WlSessionLock {
        id: session

        locked: !lockState.open
        onSecureStateChanged: {
            if (secure)
                covered.running = true;
        }

        WlSessionLockSurface {
            color: look.color

            PlainLook {
                id: look

                anchors.fill: parent
                lock: lockState
            }

            LockInput {
                anchors.fill: parent
                lock: lockState
            }
        }
    }

    LazyLoader {
        id: settings

        active: session.secure && !root.safe
        source: Qt.resolvedUrl("LockSettings.qml")
    }

    Process {
        id: covered

        command: [root.script, "--covered"]
    }

    // Tells systemd that this program still works. One that hangs is replaced.
    Process {
        id: alive

        command: [root.script, "--alive"]
        onExited: exitCode => {
            if (exitCode !== 0)
                Qt.quit();
        }
    }

    Timer {
        interval: 20000
        repeat: true
        running: session.secure
        onTriggered: alive.running = true
    }

    // Hyprland has to hear that the lock is opened before the connection to it ends.
    Timer {
        id: end

        interval: 100
        // A lock that ends before systemd knows it as started counts as a failure.
        onTriggered: covered.running ? end.restart() : Qt.quit()
    }
}
