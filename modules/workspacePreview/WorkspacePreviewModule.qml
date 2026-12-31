pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.modules.workspacePreview
import qs.services

// The workspace preview: pictures of a monitor's workspaces in a panel of the bar. This
// starts the module and connects it to the shell.
Scope {
    id: root

    function toggle(screenName: string): bool {
        const drawer = LiquidRegistry.presentation("shell-workspaces", screenName);
        drawer?.toggleFromKeyboard();
        return drawer !== null;
    }

    Variants {
        model: LiquidRegistry.chromes

        WorkspacePreviewHost {}
    }

    IpcHandler {
        target: "workspaces"

        function toggle(screenName: string): bool {
            return root.toggle(screenName);
        }
    }

    // Hyprland lets one client hold each shortcut, so an isolated instance leaves it to
    // the session's shell.
    LazyLoader {
        active: !Config.isolated

        GlobalShortcut {
            name: "workspacesToggle"
            description: "Toggle the minishell workspace preview on the focused monitor"
            onPressed: root.toggle("")
        }
    }
}
