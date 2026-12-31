// Rendering defaults; each yields to a variable already in the environment.
// OpenGL with Qt's threaded render loop: NVIDIA's driver reports no threaded
// OpenGL, so Qt would fall back to a loop that caps animations near 60fps.
// Vulkan renders the same, but each window then holds its own Vulkan device,
// about 70 MiB of video memory.
//@ pragma DefaultEnv QSG_RHI_BACKEND=opengl
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
// Subpixel text antialiasing, which Qt enables by default only on Vulkan.
//@ pragma DefaultEnv QSG_DISTANCEFIELD_ANTIALIASING=subpixel
// Collects JavaScript garbage in one go. Qt's incremental collector falls
// behind during steady animation, and each frame then costs more than the last.
//@ pragma DefaultEnv QV4_GC_TIMELIMIT=0
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.debug
import qs.services
import qs.windows

ShellRoot {
    id: shellRoot

    // Memory-only bar visibility for temporary hiding. Never persisted.
    property bool barHidden: false

    // Monitor whose bar is shown above windows, including fullscreen ones,
    // without reserving space. Empty when no bar is peeking.
    property string barPeekMonitor: ""

    function toggleIndicators(paneId: string, screenName: string): bool {
        const drawer = LiquidRegistry.presentation("shell-indicators", screenName);
        return drawer !== null && drawer.toggleFromKeyboard(paneId);
    }

    function toggleNotifications(screenName: string): bool {
        const drawer = LiquidRegistry.presentation("shell-notifications", screenName);
        drawer?.toggleFromKeyboard();
        return drawer !== null;
    }

    function toggleWorkspaces(screenName: string): bool {
        const drawer = LiquidRegistry.presentation("shell-workspaces", screenName);
        drawer?.toggleFromKeyboard();
        return drawer !== null;
    }

    function toggleBar(): bool {
        barHidden = !barHidden;
        return barHidden;
    }

    // A peek is a no-op while the bar is in view. A peek that starts before
    // Hyprland's fullscreen state is known ends once the bar turns out to be
    // in view.
    function toggleBarPeek(): bool {
        if (barPeekMonitor) {
            barPeekMonitor = "";
            return false;
        }
        const monitor = Hyprland.focusedMonitor;
        if (!monitor)
            return false;
        if (!barHidden && HyprlandService.coverageKnown && !HyprlandService.monitorCovered(monitor.name))
            return false;
        barPeekMonitor = monitor.name;
        return true;
    }

    settings.watchFiles: true
    Component.onCompleted: {
        BrightnessService.initialize();
        KeyboardBacklightService.initialize();
        AudioService.initialize();
        SoundPicker.initialize();
        WebPanels.initialize();
        NotificationService.initialize();
        OsdStatusService.initialize();
    }
    Component.onDestruction: WebPanels.end()

    SettingsWindow {
        id: settingsWindow
    }

    Connections {
        target: SessionService
        function onSettingsRequested(): void {
            settingsWindow.reveal();
        }
    }

    IpcHandler {
        target: "settings"

        function open(): void {
            settingsWindow.reveal();
        }

        function close(): void {
            settingsWindow.dismiss();
        }

        function toggle(): void {
            settingsWindow.toggle();
        }
    }

    IpcHandler {
        target: "liquid"

        function openPresentationOn(presentationId: string, screenName: string): void {
            LiquidRegistry.show(presentationId, screenName);
        }

        function closePresentationOn(presentationId: string, screenName: string): void {
            LiquidRegistry.hide(presentationId, screenName);
        }

        function togglePresentationOn(presentationId: string, screenName: string): void {
            LiquidRegistry.toggle(presentationId, screenName);
        }

        function state(presentationId: string): string {
            return LiquidRegistry.describe(presentationId);
        }

        function stateOn(presentationId: string, screenName: string): string {
            return LiquidRegistry.describe(presentationId, screenName);
        }
    }

    // Opens one indicator drawer pane, for example from a key binding. The
    // drawer takes keyboard focus. An empty pane toggles the last one shown.
    IpcHandler {
        target: "indicators"

        function open(paneId: string, screenName: string): bool {
            const drawer = LiquidRegistry.presentation("shell-indicators", screenName);
            return drawer !== null && drawer.showFromKeyboard(paneId);
        }

        function toggle(paneId: string, screenName: string): bool {
            return shellRoot.toggleIndicators(paneId, screenName);
        }

        function close(screenName: string): bool {
            const drawer = LiquidRegistry.presentation("shell-indicators", screenName);
            drawer?.hide();
            return drawer !== null;
        }
    }

    // Notifications by the ID their sender got from Notify.
    IpcHandler {
        target: "notifications"

        function list(): string {
            return JSON.stringify(NotificationService.entries.map(entry => ({
                        id: entry.serverId,
                        live: entry.live,
                        popup: entry.popup,
                        app: entry.appName,
                        summary: entry.summary,
                        actions: entry.allActions.map(action => action.identifier),
                        reply: entry.hasInlineReply
                    })));
        }
        function invoke(id: int, action: string): bool {
            const entry = NotificationService.liveEntry(id);
            if (entry)
                NotificationService.invoke(entry, action);
            return entry !== null;
        }
        function reply(id: int, text: string): bool {
            const entry = NotificationService.liveEntry(id);
            if (entry)
                NotificationService.reply(entry, text);
            return entry !== null;
        }
        function dismiss(id: int): bool {
            const entry = NotificationService.liveEntry(id);
            if (entry)
                NotificationService.dismiss(entry);
            return entry !== null;
        }
        function clear(): void {
            NotificationService.clear();
        }
        // Opens or closes the center on a monitor, the focused one if empty.
        function toggle(screenName: string): bool {
            return shellRoot.toggleNotifications(screenName);
        }
    }

    IpcHandler {
        target: "osd"

        function text(content: string): bool {
            return OsdService.showExternal({
                text: content
            });
        }

        function message(content: string): bool {
            return OsdService.showExternal({
                text: content
            });
        }

        function messageIcon(content: string, icon: string): bool {
            return OsdService.showExternal({
                text: content,
                icon
            });
        }

        function messageOn(content: string, icon: string, monitor: string): bool {
            return OsdService.showExternal({
                text: content,
                icon,
                monitor
            });
        }

        function request(json: string): bool {
            let payload;
            try {
                payload = JSON.parse(json);
            } catch (error) {
                return false;
            }
            return OsdService.showExternal(payload);
        }

        function unlock(key: string): bool {
            return OsdService.unlockExternal(key);
        }

        function unlockOn(key: string, monitor: string): bool {
            return OsdService.unlockExternal(key, monitor);
        }

        function dismiss(key: string): bool {
            return OsdService.dismissExternal(key);
        }

        function dismissOn(key: string, monitor: string): bool {
            return OsdService.dismissExternal(key, monitor);
        }
    }

    IpcHandler {
        target: "brightness"

        function adjust(change: string, monitor: string): bool {
            return BrightnessService.adjust(change, monitor || "all");
        }

        function save(): bool {
            return BrightnessService.save();
        }
        function restore(): bool {
            return BrightnessService.restore();
        }
        function available(): bool {
            return BrightnessService.available;
        }
    }

    IpcHandler {
        target: "audio"

        function available(): bool {
            return AudioService.available;
        }
        function outputs(): string {
            return AudioService.list("output");
        }
        function inputs(): string {
            return AudioService.list("input");
        }
        function cycleOutput(): bool {
            return AudioService.cycle("output");
        }
        function cycleInput(): bool {
            return AudioService.cycle("input");
        }
        function setOutput(name: string): bool {
            return AudioService.choose("output", name);
        }
        function setInput(name: string): bool {
            return AudioService.choose("input", name);
        }
        function adjustOutput(delta: int): bool {
            return AudioService.adjust("output", delta);
        }
        function adjustInput(delta: int): bool {
            return AudioService.adjust("input", delta);
        }
        function toggleOutputMute(): bool {
            return AudioService.toggleMute("output");
        }
        function toggleInputMute(): bool {
            return AudioService.toggleMute("input");
        }
    }

    IpcHandler {
        target: "workspaces"

        function toggle(screenName: string): bool {
            return shellRoot.toggleWorkspaces(screenName);
        }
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

    IpcHandler {
        target: "bar"

        function toggle(): bool {
            return shellRoot.toggleBar();
        }
        function unhide(): bool {
            shellRoot.barHidden = false;
            return shellRoot.barHidden;
        }
        function hide(): bool {
            shellRoot.barHidden = true;
            return shellRoot.barHidden;
        }
        function peek(): bool {
            return shellRoot.toggleBarPeek();
        }
    }

    component IndicatorShortcut: GlobalShortcut {
        property string paneId: ""

        onPressed: shellRoot.toggleIndicators(paneId, "")
    }

    // Hyprland lets one client hold each shortcut, so an isolated instance
    // leaves them to the session's shell.
    LazyLoader {
        active: !Config.isolated

        Scope {
            GlobalShortcut {
                name: "settingsToggle"
                description: "Toggle the minishell settings window"
                onPressed: settingsWindow.toggle()
            }

            IndicatorShortcut {
                name: "indicatorsToggle"
                description: "Toggle the minishell indicator drawer on its last pane"
            }

            IndicatorShortcut {
                name: "bluetoothToggle"
                description: "Toggle the minishell Bluetooth drawer"
                paneId: "bluetooth"
            }

            IndicatorShortcut {
                name: "networkToggle"
                description: "Toggle the minishell network drawer"
                paneId: "network"
            }

            IndicatorShortcut {
                name: "soundToggle"
                description: "Toggle the minishell sound drawer"
                paneId: "sound"
            }

            IndicatorShortcut {
                name: "batteryToggle"
                description: "Toggle the minishell battery drawer"
                paneId: "battery"
            }

            IndicatorShortcut {
                name: "controlsToggle"
                description: "Toggle the minishell controls drawer"
                paneId: "controls"
            }

            GlobalShortcut {
                name: "notificationsToggle"
                description: "Toggle the minishell notification center"
                onPressed: shellRoot.toggleNotifications("")
            }

            GlobalShortcut {
                name: "notificationsClear"
                description: "Clear every minishell notification"
                onPressed: NotificationService.clear()
            }

            GlobalShortcut {
                name: "volumeLimit"
                description: "Show the volume when it is already at its lowest or highest"
                onPressed: AudioService.showLimit("output")
            }

            GlobalShortcut {
                name: "workspacesToggle"
                description: "Toggle the minishell workspace preview on the focused monitor"
                onPressed: shellRoot.toggleWorkspaces("")
            }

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

            GlobalShortcut {
                name: "powerToggle"
                description: "Toggle the minishell power menu on the focused monitor"
                onPressed: LiquidRegistry.toggle("power", "")
            }

            GlobalShortcut {
                name: "barToggle"
                description: "Toggle the minishell top bar"
                onPressed: shellRoot.toggleBar()
            }

            GlobalShortcut {
                name: "barPeek"
                description: "Show the minishell top bar above windows until the pointer leaves it"
                onPressed: shellRoot.toggleBarPeek()
            }
        }
    }

    Variants {
        model: Quickshell.screens

        BarStrut {
            barHidden: shellRoot.barHidden
        }
    }

    Variants {
        model: Quickshell.screens

        ChromeWindow {
            barHidden: shellRoot.barHidden
            barPeekMonitor: shellRoot.barPeekMonitor
            onBarPeekEnded: {
                if (shellRoot.barPeekMonitor === monitorName)
                    shellRoot.barPeekMonitor = "";
            }
        }
    }

    Variants {
        model: Quickshell.screens

        OsdWindow {}
    }

    Variants {
        model: Quickshell.screens

        NotificationWindow {}
    }

    Variants {
        model: Quickshell.screens

        PowerWindow {}
    }

    Variants {
        model: Quickshell.screens

        ScreenCorners {}
    }

    Variants {
        model: WebPanels.configured ? Quickshell.screens : []

        WebOutsideWindow {}
    }

    // Development tools, only created in debug builds.
    LazyLoader {
        active: Config.debugMode

        DebugShell {}
    }
}
