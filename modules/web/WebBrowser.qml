pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "WebPanelLogic.js" as WebPanelLogic

// The browser of one profile. It shows every page of that profile and starts again
// after a crash, but not over and over.
Scope {
    id: root

    required property string modelData
    readonly property string profile: modelData
    readonly property var pages: WebPanels.pages.filter(page => page.profile === root.profile)
    readonly property var missingPages: root.pages.filter(page => page.wanted && !page.surface)
    readonly property bool running: main.running
    readonly property int processId: main.processId ?? 0
    // The command is not installed.
    property bool notInstalled: false
    // It ended too often in a short time.
    readonly property bool failed: failures > WebPanelLogic.retryDelays.length
    property int failures: 0
    property double startedAt: 0
    // The page a browser was just asked to open, and its address then.
    property string opening: ""
    property string openingUrl: ""

    function command(page: var, join: bool): var {
        const sites = Config.userConfigDirectory + "/web";
        const directory = `${WebPanels.dataDirectory}/${root.profile}`;
        const options = ["--browser", WebPanels.browser, "--data", directory, "--display", WebPanels.screen.socketName];
        const own = join ? ["--join"] : ["--memory", String(WebPanels.memoryLimit), "--sites", sites];
        return [Quickshell.shellPath("modules/web/browser/launch.py"), ...options, "--url", page.url, ...own, ...WebPanels.extraArguments];
    }

    // Opens the next page that has no window yet.
    function advance(): void {
        if (!WebPanels.screen || root.missingPages.length === 0 || root.failed || root.notInstalled)
            return;
        if (root.opening !== "" || joining.running || waiting.running || closing.running)
            return;
        const page = root.missingPages[0];
        const process = main.running ? joining : main;
        process.command = root.command(page, main.running);
        page.openedAt = Date.now();
        root.opening = page.name;
        root.openingUrl = page.url;
        patience.restart();
        process.running = true;
    }

    function retry(): void {
        root.failures = 0;
        root.notInstalled = false;
        waiting.stop();
        root.advance();
    }

    // Gives a new window to the page that was asked for, and returns whether it was the
    // window of that. With `drawn`, one whose name does not fit the address counts too,
    // because a browser can write an address in another way. A page that has changed or
    // gone in the meantime has no use for its window.
    function take(toplevel: var, surface: var, drawn: bool): bool {
        if (root.opening === "")
            return false;
        const fits = WebPanelLogic.fits(toplevel.appId, root.openingUrl);
        if (!fits && !(drawn && WebPanelLogic.isPageWindow(toplevel.appId)))
            return false;
        const page = root.pages.find(page => page.name === root.opening && page.url === root.openingUrl);
        if (page?.surface)
            return false;
        if (page) {
            page.adopt(surface);
            return true;
        }
        root.settle();
        toplevel.sendClose();
        root.pageClosed(null, true);
        return true;
    }

    // The browser is not expected to open a page any more.
    function settle(): void {
        root.opening = "";
        patience.stop();
    }

    // Waits before the next start, and counts an end of the browser or of a page that
    // the shell did not ask for.
    function restartLater(since: double, asked = false): void {
        const failures = asked ? 0 : root.failures;
        const next = WebPanelLogic.afterEnd(Date.now() - since, failures);
        if (!asked)
            root.failures = next.failures;
        root.settle();
        if (next.delay < 0)
            return;
        waiting.interval = next.delay;
        waiting.restart();
    }

    // A page went. That is either the browser's end, which its process reports in a
    // moment, or the page closed its own window. `asked` tells that the shell wanted it.
    function pageClosed(page: var, asked: bool): void {
        closing.since = page?.openedAt ?? 0;
        closing.asked = asked;
        closing.restart();
    }

    // Returns once the browser has ended.
    function stop(): void {
        if (main.running)
            WebPanels.screen?.end(root.processId);
    }

    onMissingPagesChanged: {
        if (root.pages.some(page => page.name === root.opening && page.surface))
            root.settle();
        Qt.callLater(root.advance);
    }
    Component.onCompleted: root.advance()
    Component.onDestruction: root.stop()

    Connections {
        target: WebPanels

        function onScreenChanged(): void {
            root.advance();
        }
        function onBrowserChanged(): void {
            if (main.running)
                root.stop();
            root.retry();
        }
    }

    Process {
        id: main

        onStarted: root.startedAt = Date.now()
    }

    // Process.exited also passes a QProcess::ExitStatus, which has no QML type
    // information. A typed handler that takes only the exit code lints cleanly.
    Connections {
        target: main

        function onExited(exitCode: int): void {
            const asked = closing.running && closing.asked;
            closing.stop();
            // Without a browser to hand its page to, it would become one itself.
            if (joining.running)
                joining.signal(15);
            if (exitCode === 127) {
                root.notInstalled = true;
                root.settle();
                return;
            }
            root.restartLater(root.startedAt, asked);
        }
    }

    // Asks the running browser for another page, and ends at once.
    Process {
        id: joining
    }

    Timer {
        id: waiting
        onTriggered: root.advance()
    }

    Timer {
        id: closing

        property double since: 0
        property bool asked: false

        interval: 500
        onTriggered: root.restartLater(closing.since, closing.asked)
    }

    // A browser that shows no page after this long is asked again.
    Timer {
        id: patience
        interval: 20000
        onTriggered: root.restartLater(Date.now())
    }
}
