pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import qs.debug
import qs.services

// Root of the development tools: lab content in every chrome surface, the
// modal previews, and the floating debug panel.
Scope {
    Variants {
        model: LiquidRegistry.surfaces.filter(surface => surface.surfaceNamespace === "minishell-chrome")

        DebugChrome {}
    }

    Variants {
        model: Quickshell.screens

        DebugModalWindow {}
    }

    Variants {
        model: Quickshell.screens

        DebugPanelWindow {}
    }

    IpcHandler {
        target: "debug"

        function showPanel(): void {
            DebugState.panelVisible = true;
        }

        function hidePanel(): void {
            DebugState.panelVisible = false;
        }

        function togglePanel(): void {
            DebugState.panelVisible = !DebugState.panelVisible;
        }

        function previewLevel(kind: string, value: real, screenName: string): bool {
            if (kind !== "volume" && kind !== "brightness")
                return false;
            return OsdService.showLevel({
                key: kind,
                label: kind === "volume" ? "Volume" : "Brightness",
                iconName: kind,
                value,
                audioSource: kind === "volume" ? false : null
            }, screenName);
        }

        function previewDevice(direction: string, deviceName: string, screenName: string): bool {
            if (direction !== "output" && direction !== "input")
                return false;
            return OsdService.showMessage({
                key: "audio-" + direction,
                cycleGroup: "audio-" + direction,
                iconName: direction === "output" ? "speaker" : "mic",
                text: deviceName
            }, screenName);
        }
    }
}
