pragma ComponentBehavior: Bound

import MinishellWebHost
import QtQuick
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell
import qs.theme

// A page of the browser and the browser's own windows over it, while one monitor shows
// them. It needs the compiled module of WebScreen, so WebPane loads it by address.
Item {
    id: root

    required property WebPage page
    // This monitor shows the page. Otherwise it only closes the panel, and keeps the
    // picture it has when the page is already open elsewhere.
    required property bool shown
    readonly property bool elsewhere: !root.shown && WebPanels.current === root.page.name

    // The views of the browser's own windows, the newest last.
    property var windowViews: []

    function takeFocus(): void {
        const views = root.windowViews;
        (views[views.length - 1] ?? pageView).takeFocus();
    }

    // Called before the view goes.
    function release(): void {
        for (const view of [pageView, ...root.windowViews])
            WebPanels.screen?.release(view);
    }

    onShownChanged: {
        if (!root.shown)
            return;
        WebPanels.screen.showOn(root);
        for (const view of [pageView, ...root.windowViews])
            view.lead();
        root.takeFocus();
    }
    // Moving a window to another layer can give it a new scene.
    Window.onWindowChanged: {
        if (root.shown)
            WebPanels.screen.showOn(root);
    }
    Component.onCompleted: {
        if (!root.shown)
            return;
        WebPanels.screen.showOn(root);
        root.takeFocus();
    }

    component BrowserWindow: WebSurfaceItem {
        id: view

        // The surfaces that belong to this window, such as its menus.
        property var parts: []

        // The view whose frames the browser waits for, when two monitors show the page.
        function lead(): void {
            if (view.surface)
                view.setPrimary();
        }

        // Qt looks for a screen that belongs to this window, and there is none. Without
        // one, a surface has neither a picture nor a place.
        function giveScreen(item: WaylandQuickItem): void {
            if (!item.output)
                item.output = WebPanels.screen?.output ?? null;
        }

        // Puts a popup where the browser asked for it, but inside the panel. Its frame
        // leaves out the shadow around it. The browser counts like `root`, and the items
        // in a window have a scale of their own.
        function place(popup: ShellSurfaceItem): void {
            const surface = popup.shellSurface as XdgSurface;
            const menu = surface?.popup;
            if (!menu)
                return;
            const frame = surface.windowGeometry;
            const base = menu.parentXdgSurface.windowGeometry;
            const corner = popup.parent.mapToItem(root, 0, 0);
            const x = corner.x + base.x + menu.unconstrainedPosition.x;
            const y = corner.y + base.y + menu.unconstrainedPosition.y;
            const insideX = Math.max(0, Math.min(x, root.width - frame.width));
            const insideY = Math.max(0, Math.min(y, root.height - frame.height));
            const place = popup.parent.mapFromItem(root, insideX - frame.x, insideY - frame.y);
            popup.x = place.x;
            popup.y = place.y;
        }

        // Follows what the browser draws over `parent`: its menus, its questions, such as
        // the one for a permission, and theirs.
        function watchParts(parent: Item): void {
            view.parts = view.parts.filter(part => part);
            const parts = [...parent.children].filter(child => child instanceof WaylandQuickItem);
            for (const part of parts.filter(part => !view.parts.includes(part))) {
                view.parts.push(part);
                // The browser closes them when the page loses the keyboard.
                part.focusOnClick = false;
                part.outputChanged.connect(() => view.giveScreen(part));
                part.childrenChanged.connect(() => Qt.callLater(view.watchParts, part));
                view.giveScreen(part);
                if (part instanceof ShellSurfaceItem) {
                    const place = () => view.place(part);
                    for (const change of [part.xChanged, part.yChanged, part.shellSurface.windowGeometryChanged])
                        change.connect(place);
                    place();
                }
                view.watchParts(part);
            }
        }

        output: WebPanels.screen.output
        onOutputChanged: view.giveScreen(view)
        // The panel moves, not the browser's window.
        moveItem: Item {}
        bufferLocked: root.elsewhere
        onChildrenChanged: Qt.callLater(view.watchParts, view)
        Component.onCompleted: {
            view.lead();
            WebPanels.screen.giveCursorTo(view);
        }
        onSurfaceChanged: view.lead()
    }

    BrowserWindow {
        id: pageView

        shellSurface: root.page.surface
        onWidthChanged: refit.restart()
        onHeightChanged: refit.restart()
    }

    // Asks a page again that settled on another size.
    Timer {
        id: refit
        interval: 30
        onTriggered: {
            const wanted = root.page.size;
            const drawn = pageView.surface?.destinationSize ?? wanted;
            if (root.shown && (drawn.width !== wanted.width || drawn.height !== wanted.height))
                root.page.fit();
        }
    }

    // The page waits while one of its windows is open.
    MouseArea {
        anchors.fill: parent
        visible: root.windowViews.length > 0
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true

        Rectangle {
            anchors.fill: parent
            color: Theme.liquidColor
            opacity: 0.6
        }
    }

    Repeater {
        model: root.page.windows

        Item {
            id: holder

            required property var modelData
            readonly property rect area: holder.modelData?.windowGeometry ?? Qt.rect(0, 0, 0, 0)

            // A window larger than the panel is asked to fit.
            function fit(): void {
                const widest = root.width - 48;
                const highest = root.height - 48;
                if (!holder.modelData || (holder.area.width <= widest && holder.area.height <= highest))
                    return;
                const size = Qt.size(Math.min(holder.area.width, widest), Math.min(holder.area.height, highest));
                WebPanels.screen.resizeWindow(holder.modelData, size);
            }

            x: Math.round((root.width - holder.area.width) / 2)
            y: Math.round((root.height - holder.area.height) / 2)
            width: holder.area.width
            height: holder.area.height
            onAreaChanged: Qt.callLater(holder.fit)
            Component.onCompleted: {
                root.windowViews = [...root.windowViews, windowView];
                if (root.shown)
                    root.takeFocus();
            }
            Component.onDestruction: {
                root.windowViews = root.windowViews.filter(view => view !== windowView);
                if (root.shown)
                    root.takeFocus();
            }

            BrowserWindow {
                id: windowView

                x: -holder.area.x
                y: -holder.area.y
                shellSurface: holder.modelData
            }
        }
    }
}
