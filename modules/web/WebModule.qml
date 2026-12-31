pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.modules.web
import qs.services

// Web panels: websites in panels that grow from a screen edge. This starts the module and
// connects it to the shell.
Scope {
    id: root

    Component.onCompleted: NotificationService.addSiteOpener(host => WebPanels.showSite(host))
    Component.onDestruction: WebPanels.end()

    // The panels are part of each monitor's chrome window.
    Variants {
        model: LiquidRegistry.chromes

        WebDrawers {}
    }

    Variants {
        model: WebPanels.configured ? Quickshell.screens : []

        WebOutsideWindow {}
    }

    // Web panels by their name in web.panels. An empty monitor is the focused one.
    IpcHandler {
        target: "web"

        function toggle(name: string): bool {
            return WebPanels.toggle(name);
        }
        function toggleOn(name: string, screenName: string): bool {
            return WebPanels.toggle(name, screenName);
        }
        function open(name: string): bool {
            return WebPanels.show(name);
        }
        function openOn(name: string, screenName: string): bool {
            return WebPanels.show(name, screenName);
        }
        function close(): void {
            WebPanels.hide();
        }
        function list(): string {
            return JSON.stringify(WebPanels.pages.map(page => ({
                        name: page.name,
                        edge: page.edge,
                        profile: page.profile,
                        loaded: page.surface !== null,
                        width: page.size.width,
                        height: page.size.height,
                        monitor: WebPanels.current === page.name ? WebPanels.monitor : ""
                    })));
        }
    }

    // Hyprland lets one client hold each shortcut, so an isolated instance leaves them to
    // the session's shell.
    LazyLoader {
        active: !Config.isolated

        Variants {
            model: WebPanels.names

            GlobalShortcut {
                required property string modelData

                name: "web-" + modelData
                description: `Toggle the ${modelData} web panel, or show it while held`
                onPressed: WebPanels.press(modelData)
                onReleased: WebPanels.release(modelData)
            }
        }
    }
}
