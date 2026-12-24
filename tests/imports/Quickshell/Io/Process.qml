import QtQuick

// Test stand-in for Quickshell's Process. Tests end a run with finish().
QtObject {
    id: root

    property var command: []
    property bool running: false
    property var stdout: null
    property var stderr: null
    property int starts: 0

    signal exited(int exitCode, int exitStatus)

    function finish(exitCode = 0): void {
        root.running = false;
        root.exited(exitCode, 0);
    }

    onRunningChanged: {
        if (root.running)
            root.starts++;
    }
}
