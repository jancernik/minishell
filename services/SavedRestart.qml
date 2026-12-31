import QtQuick
import Quickshell

// Restarts the shell once the setting that asks for it is saved, so the new one reads it.
Timer {
    id: root

    property bool wanted: false

    interval: 200
    repeat: true
    running: root.wanted && !Config.isolated
    onTriggered: {
        if (Config.dirty || Config.saving || Config.saveQueued)
            return;
        root.stop();
        Quickshell.execDetached([Quickshell.shellDir + "/run.sh", "--restart"]);
    }
}
