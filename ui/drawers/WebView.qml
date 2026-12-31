pragma ComponentBehavior: Bound

import MinishellWebHost
import QtQuick
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell
import qs.services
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

        // Menus open inside the panel, which cuts off what goes past its edge.
        property var watchedPopups: []

        // The view whose frames the browser waits for, when two monitors show the page.
        function lead(): void {
            if (view.surface)
                view.setPrimary();
        }

        // Puts a popup where the browser asked for it, but inside the panel. Its frame
        // leaves out the shadow around it. Qt looks for a screen that belongs to this
        // window, and there is none. A popup without one has neither a picture nor a place.
        function place(popup: ShellSurfaceItem): void {
            const surface = popup.shellSurface as XdgSurface;
            const menu = surface?.popup;
            if (!menu)
                return;
            if (!popup.output)
                popup.output = WebPanels.screen?.output ?? null;
            const frame = surface.windowGeometry;
            const base = menu.parentXdgSurface.windowGeometry;
            const corner = popup.parent.mapToItem(root, 0, 0);
            const x = corner.x + base.x + menu.unconstrainedPosition.x;
            const y = corner.y + base.y + menu.unconstrainedPosition.y;
            popup.x = Math.max(0, Math.min(x, root.width - frame.width)) - corner.x - frame.x;
            popup.y = Math.max(0, Math.min(y, root.height - frame.height)) - corner.y - frame.y;
        }

        // Follows the popups of `parent`, and theirs.
        function watchPopups(parent: Item): void {
            view.watchedPopups = view.watchedPopups.filter(popup => popup);
            const popups = [...parent.children].filter(child => child instanceof ShellSurfaceItem);
            for (const popup of popups.filter(popup => !view.watchedPopups.includes(popup))) {
                view.watchedPopups.push(popup);
                // A menu closes when the page loses the keyboard to it.
                popup.focusOnClick = false;
                const place = () => view.place(popup);
                for (const change of [popup.xChanged, popup.yChanged, popup.outputChanged])
                    change.connect(place);
                popup.shellSurface.windowGeometryChanged.connect(place);
                popup.childrenChanged.connect(() => Qt.callLater(view.watchPopups, popup));
                place();
            }
        }

        output: WebPanels.screen.output
        onOutputChanged: {
            if (!view.output)
                view.output = WebPanels.screen?.output ?? null;
        }
        // The panel moves, not the browser's window.
        moveItem: Item {}
        bufferLocked: root.elsewhere
        onChildrenChanged: Qt.callLater(view.watchPopups, view)
        Component.onCompleted: {
            view.lead();
            WebPanels.screen.giveCursorTo(view);
        }
        onSurfaceChanged: view.lead()
        Component.onDestruction: WebPanels.screen?.release(view)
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
            if (root.shown && (pageView.width !== wanted.width || pageView.height !== wanted.height))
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
