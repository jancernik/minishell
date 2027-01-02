pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.liquid
import qs.theme
import qs.ui.components
import "WebPanelLogic.js" as WebPanelLogic

// One web panel on one monitor: its page, or the reason there is none.
LiquidDrawerPane {
    id: root

    required property string modelData
    required property LiquidDrawerGroup drawer
    // Where the bar ends at rest.
    required property real reservedEdge
    // The drawer is open here with this panel.
    readonly property bool shown: (root.drawer?.open ?? false) && root.drawer.activePaneId === root.paneId
    readonly property var page: WebPanels.pages.find(page => page.name === root.modelData) ?? null
    readonly property var settings: root.page?.panel ?? null
    readonly property real scaling: root.drawer?.liquidSurface?.devicePixelRatio || 1
    readonly property bool placed: {
        // A window has some other size until it is on its monitor.
        const drawer = root.drawer;
        const screen = Quickshell.screens.find(screen => screen.name === drawer?.monitorName);
        if (!root.settings || !screen)
            return false;
        return drawer.sceneWidth === screen.width && drawer.sceneHeight === screen.height;
    }
    readonly property size panelSize: {
        const drawer = root.drawer;
        if (!root.placed)
            return Qt.size(drawer?.fallbackContentWidth ?? 0, drawer?.fallbackContentHeight ?? 0);
        // The page keeps its size while the bar comes and goes. Only a panel that fills
        // the screen takes the bar's room, and gives it back once the bar is there.
        const fills = root.settings.height === 100 && drawer.contactY < root.reservedEdge;
        const inset = fills ? 0 : root.reservedEdge;
        const size = WebPanelLogic.panelSize(root.settings, drawer.sceneWidth, drawer.sceneHeight, inset, root.scaling);
        return Qt.size(size.width, size.height);
    }
    readonly property rect pageArea: {
        const edge = root.page?.edge ?? "top";
        const area = WebPanelLogic.pageArea(edge, root.panelSize.width, root.panelSize.height, root.scaling);
        return Qt.rect(area.x, area.y, area.width, area.height);
    }
    readonly property size pageSize: Qt.size(root.pageArea.width, root.pageArea.height)
    readonly property var browser: WebPanels.browserOf(root.page)
    readonly property string problem: {
        if (WebPanels.screenError !== "")
            return "screen";
        if (WebPanels.building)
            return "building";
        if (root.browser?.notInstalled)
            return "browser";
        return root.browser?.failed ? "ended" : "";
    }

    // The page takes the size of the panel that shows it, and before that of any.
    function claim(): void {
        if (!root.page || !root.placed)
            return;
        const size = root.page.size;
        if (root.shown || size.width <= 0 || size.height <= 0)
            root.page.size = root.pageSize;
    }

    function takeFocus(): void {
        const page = view.item as WebView;
        if (page)
            page.takeFocus();
        else
            message.forceActiveFocus();
    }

    paneId: root.modelData
    paneWidth: root.panelSize.width
    paneHeight: root.panelSize.height
    onPageChanged: root.claim()
    onPageSizeChanged: root.claim()
    onShownChanged: {
        root.claim();
        if (root.shown)
            root.takeFocus();
    }
    Component.onCompleted: root.claim()

    Loader {
        id: view

        // The view exists only while it can be seen, so a hidden page gets no frames
        // and draws nothing.
        readonly property bool wanted: root.visible && !!root.page?.surface && WebPanels.screen !== null

        x: root.pageArea.x
        y: root.pageArea.y
        width: root.pageSize.width
        height: root.pageSize.height
        clip: true
        onWantedChanged: {
            if (!view.wanted) {
                (view.item as WebView)?.release();
                view.source = "";
                return;
            }
            view.setSource("WebView.qml", {
                page: root.page,
                shown: Qt.binding(() => root.shown)
            });
        }
    }

    // Rounds the page's corners inside the panel.
    Rectangle {
        readonly property int thickness: 6

        visible: view.item !== null
        x: view.x - thickness
        y: view.y - thickness
        width: view.width + 2 * thickness
        height: view.height + 2 * thickness
        color: "transparent"
        radius: UiMetrics.cardRadius + thickness
        border.width: thickness
        border.color: Theme.liquidColor
    }

    FocusScope {
        id: message

        readonly property string browserName: WebPanelLogic.browserName(WebPanels.browser)

        anchors.fill: parent
        visible: view.item === null
        Keys.onEscapePressed: WebPanels.hide()

        Column {
            anchors.centerIn: parent
            visible: root.problem !== ""
            spacing: UiMetrics.rowGap

            UiStateMessage {
                width: Math.min(360, root.width - 2 * UiMetrics.drawerPadding)
                iconName: root.problem === "building" ? "web" : "error"
                title: {
                    if (root.problem === "building")
                        return "Preparing web panels";
                    if (root.problem === "browser")
                        return `${message.browserName} isn't installed`;
                    return root.problem === "ended" ? "The page keeps closing" : "Web panels couldn't be built";
                }
                detail: {
                    if (root.problem === "building")
                        return "";
                    if (root.problem === "browser")
                        return "Web panels need it, or another browser based on Chromium that you choose in the settings.";
                    if (root.problem === "ended")
                        return `${message.browserName} ended several times in a row.`;
                    return WebPanels.screenError.split("\n").slice(-3).join("\n");
                }
            }

            UiButton {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.problem !== "building"
                text: "Try again"
                onClicked: WebPanels.show(root.modelData, WebPanels.monitor)
            }
        }
    }
}
