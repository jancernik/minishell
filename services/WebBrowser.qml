pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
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
    // The page a browser was just asked to open.
    property string opening: ""

    function command(page: var, join: bool): var {
        const sites = Config.userConfigDirectory + "/web";
        const directory = `${WebPanels.dataDirectory}/${root.profile}`;
        const options = ["--browser", WebPanels.browser, "--data", directory, "--display", WebPanels.screen.socketName];
        const own = join ? ["--join"] : ["--memory", String(WebPanels.memoryLimit), "--sites", sites];
        return [Quickshell.shellPath("web/launch.py"), ...options, "--url", page.url, ...own, ...WebPanels.extraArguments];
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
        patience.restart();
        process.running = true;
    }

    function retry(): void {
        root.failures = 0;
        root.notInstalled = false;
        waiting.stop();
        root.advance();
    }

    // Counts an end of the browser, or of a page, and waits before the next start.
    function restartLater(since: double): void {
        const next = WebPanelLogic.afterEnd(Date.now() - since, root.failures);
        root.failures = next.failures;
        root.opening = "";
        patience.stop();
        if (next.delay < 0)
            return;
        waiting.interval = next.delay;
        waiting.restart();
    }

    // A page went. That is either the browser's end, which its process reports in a
    // moment, or the page closed its own window.
    function pageClosed(page: var): void {
        closing.since = page.openedAt;
        closing.restart();
    }

    // Returns once the browser has ended.
    function stop(): void {
        if (main.running)
            WebPanels.screen?.end(root.processId);
    }

    onMissingPagesChanged: {
        if (root.pages.some(page => page.name === root.opening && page.surface)) {
            root.opening = "";
            patience.stop();
        }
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
            closing.stop();
            // Without a browser to hand its page to, it would become one itself.
            if (joining.running)
                joining.signal(15);
            if (exitCode === 127) {
                root.notInstalled = true;
                root.opening = "";
                patience.stop();
                return;
            }
            root.restartLater(root.startedAt);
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

        interval: 500
        onTriggered: root.restartLater(closing.since)
    }

    // A browser that shows no page after this long is asked again.
    Timer {
        id: patience
        interval: 20000
        onTriggered: root.restartLater(Date.now())
    }
}
