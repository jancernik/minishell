import QtQuick
import Quickshell
import qs.services

// The shell's side of the lock screen. The lock itself is a program of its own, which
// lock.sh starts.
Scope {
    readonly property string command: Quickshell.shellDir + "/modules/lock/lock.sh"

    Component.onCompleted: {
        SessionService.lockCommand = [command];
        if (!Config.isolated)
            Quickshell.execDetached([command, "--resume"]);
    }
}
