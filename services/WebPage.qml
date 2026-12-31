import QtQuick
import Quickshell
import "WebPanelLogic.js" as WebPanelLogic

// The page of one web panel. It stays loaded while no monitor shows it.
Scope {
    id: root

    // The panel's name in web.panels.
    required property string modelData
    readonly property string name: modelData
    // Its settings. They hold their last values while the panel is being removed.
    property var panel: null
    readonly property string url: panel?.url ?? ""
    readonly property string profile: panel ? WebPanelLogic.profileOf(panel) : ""
    readonly property string edge: panel?.edge ?? "top"
    // Set once the page should be loaded.
    property bool wanted: false
    // The browser's window with the page, as an XdgSurface, or null.
    property var surface: null
    // Other windows of the browser that belong over this page, such as the one to
    // choose a file.
    property var windows: []
    property size size: Qt.size(0, 0)
    // The page fills its panel as if that were the screen, such as a video.
    property bool fullscreen: false
    // Only the open page counts as looked at. Others may notify, and a browser refuses to
    // show a question of a page behind another.
    readonly property bool active: WebPanels.current === root.name
    // When the page asked for its window.
    property double openedAt: 0

    function fit(): void {
        if (root.surface && root.size.width > 0 && root.size.height > 0)
            WebPanels.screen?.resize(root.surface, root.size, root.fullscreen, root.active);
    }

    function adopt(surface: var): void {
        root.surface = surface;
        const toplevel = surface.toplevel;
        const {
            setFullscreen,
            unsetFullscreen,
            setMaximized,
            unsetMaximized
        } = toplevel;
        root.fullscreen = false;
        setFullscreen.connect(() => root.fullscreen = true);
        unsetFullscreen.connect(() => root.fullscreen = false);
        for (const wish of [setFullscreen, unsetFullscreen, setMaximized, unsetMaximized])
            wish.connect(() => Qt.callLater(root.fit));
        surface.surface.surfaceDestroyed.connect(() => {
            if (root?.surface !== surface)
                return;
            WebPanels.browserOf(root)?.pageClosed(root);
            root.surface = null;
        });
        root.fit();
    }

    function adoptWindow(surface: var): void {
        if (root.windows.includes(surface))
            return;
        root.windows = [...root.windows, surface];
        surface.surface.surfaceDestroyed.connect(() => {
            if (root)
                root.windows = root.windows.filter(window => window !== surface);
        });
    }

    onSizeChanged: root.fit()
    onActiveChanged: root.fit()
    // The browser opens the new address in a new window.
    onUrlChanged: root.surface?.toplevel.sendClose()
    Component.onDestruction: root.surface?.toplevel.sendClose()
}
