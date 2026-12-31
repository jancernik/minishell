pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.services
import "PreviewLogic.js" as PreviewLogic

// What the workspace preview needs of Hyprland beyond HyprlandService: the windows in
// their places, how they are drawn, switching with an animation of the preview's own,
// and the workspace keys.
Singleton {
    id: root

    // The windows on ordinary workspaces, as PreviewLogic.windows() gives them.
    property var windows: []
    // How Hyprland draws windows and animates workspaces, as windowStyle() and
    // workspaceAnimation() of PreviewLogic give it. Read by refreshStyle().
    property var windowStyle: PreviewLogic.windowStyle([])
    property var workspaceAnimation: null
    // Different each time the keys are taken, and 0 while they are not.
    property int workspaceKeysTaken: 0
    property int workspaceKeysSequence: 0
    // What has taken them.
    property var _workspaceKeyOwners: []
    property bool _suspensionPending: false

    // The key of the workspace on screen was pressed, or any workspace key while
    // they are taken. `number` is the key's.
    signal workspaceKeyPressed(int number)
    // Hyprland may have told hidden windows again to stop drawing. `windows` is
    // up to date.
    signal windowsSuspended

    function updateWindows(state: var): void {
        const windows = PreviewLogic.windows(state);
        if (JSON.stringify(root.windows) !== JSON.stringify(windows))
            root.windows = windows;
        if (root._suspensionPending) {
            root._suspensionPending = false;
            root.windowsSuspended();
        }
    }

    // Goes to a workspace without Hyprland's animation, for a caller that shows
    // the change itself. Needs `workspaceAnimation`.
    function switchInstantly(workspaceId: int): void {
        const code = PreviewLogic.instantSwitch(workspaceId, root.workspaceAnimation);
        animationOff.restart();
        Quickshell.execDetached(["hyprctl", "eval", code]);
    }

    // Lets windows on hidden workspaces draw until windowsSuspended().
    function wakeWindows(addresses: var): void {
        const code = PreviewLogic.wakeWindows(addresses);
        if (code !== "")
            Quickshell.execDetached(["hyprctl", "eval", code]);
    }

    // Has the workspace keys come here in place of switching, until every `owner`
    // has given them back.
    function takeWorkspaceKeys(owner: var, taken: bool): void {
        root._workspaceKeyOwners = PreviewLogic.holders(root._workspaceKeyOwners, owner, taken);
        root.workspaceKeysTaken = root._workspaceKeyOwners.length > 0 ? ++root.workspaceKeysSequence : 0;
        workspaceKeysWriter.request();
    }

    function refreshStyle(): void {
        styleProbe.request();
    }

    function updateStyle(text: string): void {
        try {
            const style = JSON.parse(text);
            if (!animationOff.running)
                root.workspaceAnimation = PreviewLogic.workspaceAnimation(style.animations, style.options);
            const windowStyle = PreviewLogic.windowStyle(style.options);
            if (JSON.stringify(windowStyle) !== JSON.stringify(root.windowStyle))
                root.windowStyle = windowStyle;
        } catch (error) {
            root.workspaceAnimation = null;
        }
    }

    // Hyprland's workspace animation is off for a moment after an instant switch.
    // An answer from then says nothing about it.
    Timer {
        id: animationOff
        interval: 200
    }

    // Tells the key bindings through a variable they read. A binding takes the
    // keys back when it still has the same value a moment after a key.
    ProbeProcess {
        id: workspaceKeysWriter

        command: ["hyprctl", "eval", `MinishellTakesWorkspaceKeys = ${root.workspaceKeysTaken || false}`]
        stdout: StdioCollector {}
    }

    ProbeProcess {
        id: styleProbe

        readonly property string script: `printf '{"animations":%s,"options":[' "$(hyprctl -j animations)"
            separator=
            for option; do printf '%s%s' "$separator" "$(hyprctl -j getoption "$option")"; separator=,; done
            printf ']}'`

        command: ["sh", "-c", script, "sh"].concat(PreviewLogic.styleOptions)
        stdout: StdioCollector {
            onStreamFinished: root.updateStyle(text)
        }
    }

    Connections {
        target: HyprlandService

        function onStateRead(state: var): void {
            root.updateWindows(state);
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            if (HyprlandService.coverageEvents.includes(event.name))
                root._suspensionPending = true;
            const number = event.name === "custom" ? PreviewLogic.workspaceKey(event.data) : 0;
            if (number > 0)
                root.workspaceKeyPressed(number);
        }
    }

    Component.onCompleted: {
        workspaceKeysWriter.request();
        HyprlandService.refreshCoverage();
    }
}
