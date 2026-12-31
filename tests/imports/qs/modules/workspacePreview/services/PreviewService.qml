pragma Singleton

import QtQuick

// Stand-in for the preview's PreviewService. Tests set the state and read what was asked for.
QtObject {
    id: root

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
    // Ids of the workspaces gone to with the picture.
    property var switches: []
    property var keyOwners: []
    property var woken: []

    signal workspaceKeyPressed(int number)
    signal windowsSuspended

    function refreshStyle(): void {
    }
    function takeWorkspaceKeys(owner: var, taken: bool): void {
        root.keyOwners = root.keyOwners.filter(other => other !== owner).concat(taken ? [owner] : []);
    }
    function wakeWindows(addresses: var): void {
        root.woken = root.woken.concat([addresses]);
    }
    function switchInstantly(id: int): void {
        root.switches = root.switches.concat(id);
    }
}
