pragma Singleton

import QtQuick

// Stand-in for services/HyprlandService.qml. Tests set the state and read what was asked for.
QtObject {
    id: root

    property string focusedMonitorName: "A"
    property var specialMonitors: []
    property bool covered: false
    // Ids of the workspaces gone to.
    property var plainSwitches: []
    property var answeredSoundKeys: []

    signal soundKeyPressed(string kind, int press)
    signal soundKeyReleased

    function monitorCovered(_monitorName: string): bool {
        return root.covered;
    }
    function refreshCoverage(): void {
    }
    function answerSoundKey(press: int): void {
        root.answeredSoundKeys = root.answeredSoundKeys.concat(press);
    }
    function focusWorkspace(id: int): void {
        root.plainSwitches = root.plainSwitches.concat(id);
    }
    function toplevelForAddress(address: string): var {
        return {
            wayland: address
        };
    }
}
