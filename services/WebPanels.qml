pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "WebPanelLogic.js" as WebPanelLogic

// The web panels in web.panels: their pages, the browsers that draw them and which one
// is open. One panel is open at a time, on one monitor. The drawers on that monitor
// show it. Nothing runs while no panel is configured.
Singleton {
    id: root

    // An instance beside the session's shell would open its pages in that shell's
    // browsers, so it needs a directory of its own to have any.
    readonly property string dataOverride: String(Quickshell.env("MINISHELL_WEB_DATA") ?? "")
    readonly property string dataDirectory: {
        const xdg = String(Quickshell.env("XDG_DATA_HOME") ?? "");
        const home = xdg.startsWith("/") ? xdg : String(Quickshell.env("HOME")) + "/.local/share";
        return root.dataOverride || home + "/minishell-web";
    }
    readonly property var extraArguments: {
        return String(Quickshell.env("MINISHELL_WEB_ARGUMENTS") ?? "").split(" ").filter(argument => argument !== "");
    }
    readonly property bool enabled: !Config.isolated || root.dataOverride !== ""

    readonly property string browser: Config.stringValue("web.browser", "chromium")
    readonly property int memoryLimit: Config.intValue("web.memoryLimit", 4)
    // The configured panels, as Config.entries() gives them.
    readonly property var panels: root.enabled ? Config.entries("web.panels") : []
    readonly property var names: root.panels.map(panel => panel.name)
    readonly property bool configured: root.panels.length > 0
    readonly property var pages: pageModel.instances
    readonly property var browsers: browserModel.instances

    // The open panel and its monitor, or empty.
    property string current: ""
    property string monitor: ""

    // The screen the pages are drawn on, or null until it is ready.
    property var screen: null
    // Why there is no screen, or empty.
    property string screenError: ""

    // The open panel when a shortcut went down, to return to after a peek.
    property string _heldName: ""
    property string _nameBefore: ""
    property string _monitorBefore: ""
    property double _heldAt: 0

    // Makes the shell load the pages.
    function initialize(): void {
    }

    function page(name: string): var {
        return root.pages.find(page => page.name === name) ?? null;
    }

    function browserOf(page: var): var {
        return root.browsers.find(browser => browser.profile === page?.profile) ?? null;
    }

    function show(name: string, monitor = ""): bool {
        const target = monitor || HyprlandService.focusedMonitorName;
        const page = root.page(name);
        if (!page || !target)
            return false;
        page.wanted = true;
        const browser = root.browserOf(page);
        if (browser?.failed || browser?.notInstalled)
            browser.retry();
        if (root.screenError !== "")
            root.build();
        // Both change in one step, so no monitor shows the panel in between.
        if (root.monitor !== target)
            root.current = "";
        root.monitor = target;
        root.current = name;
        return true;
    }

    function hide(): void {
        root.current = "";
        root.monitor = "";
    }

    function toggle(name: string, monitor = ""): bool {
        const target = monitor || HyprlandService.focusedMonitorName;
        if (root.current === name && root.monitor === target) {
            root.hide();
            return true;
        }
        return root.show(name, target);
    }

    // A shortcut went down. It toggles its panel, and one that is held returns to
    // what was open before.
    function press(name: string): void {
        root._heldName = name;
        root._nameBefore = root.current;
        root._monitorBefore = root.monitor;
        root._heldAt = Date.now();
        root.toggle(name);
    }

    function release(name: string): void {
        if (root._heldName !== name)
            return;
        root._heldName = "";
        if (Date.now() - root._heldAt < WebPanelLogic.peekAfter)
            return;
        if (root._nameBefore !== "")
            root.show(root._nameBefore, root._monitorBefore);
        else
            root.hide();
    }

    // Lets the browsers save what they have. Called before the shell goes, because their
    // processes are killed together with it.
    function end(): void {
        root.screen?.end();
    }

    function build(): void {
        root.screenError = "";
        builder.running = true;
    }

    // The compiled module fits the installed Qt now.
    function createScreen(): void {
        const component = Qt.createComponent("WebScreen.qml");
        if (component.status !== Component.Ready) {
            root.screenError = component.errorString();
            console.warn("Web panels: " + component.errorString());
            return;
        }
        const screen = component.createObject(root, {
            socketName: `minishell-web-${Quickshell.processId}-${Date.now()}`
        });
        screen.windowOpened.connect(root.placeWindow);
        screen.activationRequested.connect(root.reveal);
        const ready = () => {
            if (screen.output)
                root.screen = screen;
        };
        screen.outputChanged.connect(ready);
        ready();
    }

    function placeWindow(toplevel: var, surface: var): void {
        const client = root.screen.processOf(surface.surface);
        const browser = root.browsers.find(browser => browser.processId === client) ?? null;
        const adopt = () => {
            const candidates = (browser?.pages ?? root.pages).filter(page => page.wanted && !page.surface);
            if (!root.pages.some(page => page.surface === surface))
                WebPanelLogic.pageFor(toplevel.appId, candidates)?.adopt(surface);
        };
        toplevel.appIdChanged.connect(adopt);
        adopt();
        // A window draws nothing before it is told a size.
        if (!root.pages.some(page => page.surface === surface))
            root.screen.resizeWindow(surface, Qt.size(0, 0));
        surface.surface.hasContentChanged.connect(() => {
            if (!surface.surface?.hasContent || root.pages.some(page => page.surface === surface))
                return;
            const pages = browser?.pages ?? [];
            const owner = pages.find(page => page.name === root.current) ?? pages.find(page => page.surface);
            owner?.adoptWindow(surface);
        });
    }

    // A click on a notification asks for the page it came from. A browser also asks
    // while it starts, which opens nothing.
    function reveal(surface: var): void {
        const page = root.pages.find(page => page.surface?.surface === surface);
        if (page && Date.now() - page.openedAt > 10000 && page.name !== root.current)
            root.show(page.name);
    }

    function syncPages(): void {
        for (const page of root.pages) {
            const panel = root.panels.find(panel => panel.name === page.name);
            if (!panel)
                continue;
            page.panel = panel;
            if (panel.preload)
                page.wanted = true;
        }
        if (root.current !== "" && !root.names.includes(root.current))
            root.hide();
    }

    // The open panel goes with its monitor, and does not return with it.
    Connections {
        target: Quickshell

        function onScreensChanged(): void {
            if (root.monitor !== "" && !Quickshell.screens.some(screen => screen.name === root.monitor))
                root.hide();
        }
    }

    onPanelsChanged: Qt.callLater(root.syncPages)
    onPagesChanged: root.syncPages()
    onConfiguredChanged: {
        if (root.configured && !root.screen && !builder.running)
            root.build();
    }
    Component.onCompleted: {
        if (root.configured && !builder.running)
            root.build();
    }

    // The module uses Qt's private interfaces, so an update of Qt needs a new one.
    Process {
        id: builder

        command: [Quickshell.shellPath("native/build.sh"), "--if-needed"]
        stderr: StdioCollector {
            id: buildErrors
        }
    }

    Connections {
        target: builder

        function onExited(exitCode: int): void {
            if (exitCode === 0) {
                root.createScreen();
                return;
            }
            root.screenError = buildErrors.text.trim() || "The build failed.";
            console.warn("Web panels: " + root.screenError);
        }
    }

    Variants {
        id: pageModel
        model: root.names

        WebPage {}
    }

    Variants {
        id: browserModel
        model: root.screen ? WebPanelLogic.profiles(root.panels) : []

        WebBrowser {}
    }
}
