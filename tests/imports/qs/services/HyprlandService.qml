pragma Singleton

import QtQuick

// Stand-in for services/HyprlandService.qml. Tests set the state and read what was asked for.
QtObject {
    id: root

    property string focusedMonitorName: "A"
    property var workspaceAnimation: ({})
    property var windows: []
    property var windowStyle: ({
            rounding: 0,
            borderWidth: 0,
            activeBorder: "#ffffff",
            inactiveBorder: "#000000",
            blur: 0,
            contrast: 1
        })
    property var specialMonitors: []
    property var specialPanels: []
    property bool covered: false
    // Ids of the workspaces gone to with the picture, and in the ordinary way.
    property var switches: []
    property var plainSwitches: []
    property var keyOwners: []
    property var woken: []

    property var answeredSoundKeys: []

    signal workspaceKeyPressed(int number)
    signal soundKeyPressed(string kind, int press)
    signal soundKeyReleased
    signal windowsSuspended

    function monitorCovered(_monitorName: string): bool {
        return root.covered;
    }
    function refreshCoverage(): void {
    }
    function refreshStyle(): void {
    }
    function takeWorkspaceKeys(owner: var, taken: bool): void {
        root.keyOwners = root.keyOwners.filter(other => other !== owner).concat(taken ? [owner] : []);
    }
    function answerSoundKey(press: int): void {
        root.answeredSoundKeys = root.answeredSoundKeys.concat(press);
    }
    function wakeWindows(addresses: var): void {
        root.woken = root.woken.concat([addresses]);
    }
    function focusWorkspace(id: int): void {
        root.plainSwitches = root.plainSwitches.concat(id);
    }
    function switchInstantly(id: int): void {
        root.switches = root.switches.concat(id);
    }
    function toplevelForAddress(address: string): var {
        return {
            wayland: address
        };
    }
}
