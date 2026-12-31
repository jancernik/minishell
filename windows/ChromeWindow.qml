pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Wayland
import qs.liquid
import qs.services
import qs.theme
import qs.ui
import qs.ui.bar
import qs.ui.drawers
import "../liquid/LiquidBarGeometry.js" as LiquidBarGeometry
import "../liquid/LiquidGeometry.js" as LiquidGeometry

// Every shell surface on one monitor. Each shape below registers itself for
// painting and input.
LiquidSurface {
    id: root

    readonly property var osdPresentation: LiquidRegistry.presentation("shell-osd", LiquidRegistry.monitorName(root))
    readonly property bool osdPresented: osdPresentation?.presented ?? false
    property bool barHidden: false
    property string barPeekMonitor: ""
    // A fullscreen window covers the top layer, and the bar with it.
    readonly property bool barCovered: HyprlandService.monitorCovered(root.monitorName)
    // The workspace preview hangs from the bar, so it brings the bar into view.
    readonly property bool barPeekRequested: {
        const chosen = root.barPeekMonitor !== "" && root.barPeekMonitor === root.monitorName;
        return chosen || workspacePreview.open || workspacePreview.lingering;
    }
    // A peek only lifts a bar that is out of view, or about to be.
    readonly property bool barPeeking: {
        const outOfView = root.barHidden || root.barCovered || workspacePreview.growsToFullscreen;
        return root.barPeekRequested && outOfView;
    }
    // Set while the bar is above windows, through the slide out after a peek.
    property bool barLifted: false
    // Set from the end of a peek over a fullscreen window until that window is
    // gone. Hyprland keeps showing a surface that came down from the overlay
    // layer meanwhile, so the bar stays out of view on its own.
    property bool barWithheld: false
    // Set while the surface is above a fullscreen window for a web panel, without the bar.
    property bool panelLifted: false
    // Fraction of the bar and its edge corners moved above the screen.
    property real barSlide: 0
    readonly property bool barShown: root.barSlide < 1
    // Ends on a whole display pixel at any scale, so the bar's edge is sharp.
    readonly property real barHeight: LiquidGeometry.wholePixels(Theme.barHeight, root.devicePixelRatio)
    readonly property real barSlideOffset: -root.barSlide * (root.barHeight + ScreenShape.radius)
    property bool _barPeekHovered: false

    // The peek ends: the pointer left the bar after entering it, or the bar
    // came into view on its own.
    signal barPeekEnded

    function slideBar(target: real): void {
        if (barSlideAnimation.running && barSlideAnimation.to === target)
            return;
        barSlideAnimation.stop();
        if (root.barSlide === target)
            return;
        barSlideAnimation.to = target;
        barSlideAnimation.start();
    }

    function placeBar(target: real): void {
        barSlideAnimation.stop();
        root.barSlide = target;
    }

    // Quickshell sends a layer change with the next frame, and a covered
    // surface may never get one. A surface mapped anew starts on its layer.
    // Quickshell still uses a surface after telling this window its size, so one that is
    // unmapped from a change of size would crash the shell. It goes a moment later.
    function remap(): void {
        Qt.callLater(root.unmap);
    }

    property bool mapped: true
    visible: root.mapped && !WebPanels.preparing

    function unmap(): void {
        root.mapped = false;
        Qt.callLater(root.map);
    }

    function map(): void {
        root.mapped = true;
    }

    // The module for web panels came after this window.
    Connections {
        target: WebPanels

        function onScreenChanged(): void {
            if (WebPanels.screen && root.visible)
                root.remap();
        }
    }

    function endRedundantPeek(): void {
        if (root.barPeekRequested && !root.barPeeking && HyprlandService.coverageKnown)
            root.barPeekEnded();
    }

    // Moves the bar to where hidden, peeking and covered put it. Under a
    // fullscreen window the bar is out of view on the top layer, so it moves
    // there without animating.
    function syncBar(): void {
        if (root.barPeeking) {
            if (!root.barLifted) {
                if (root.barCovered) {
                    root.placeBar(1);
                    root.remap();
                }
                root.barLifted = true;
            }
            root.slideBar(0);
            return;
        }
        if (root.barPeekRequested && HyprlandService.coverageKnown)
            Qt.callLater(root.endRedundantPeek);
        if (root.barLifted) {
            if (root.barHidden || root.barCovered) {
                root.slideBar(1);
                return;
            }
            root.barLifted = false;
            root.slideBar(0);
            return;
        }
        if (root.barCovered) {
            root.placeBar(root.barHidden || root.barWithheld || root.panelLifted ? 1 : 0);
            return;
        }
        root.barWithheld = false;
        root.slideBar(root.barHidden ? 1 : 0);
    }

    // Brings the surface above a fullscreen window while a web panel is on it. The
    // panel then hangs from the screen's edge.
    function syncPanel(): void {
        // A surface that is mapped anew has no size at first, and its panels close for that
        // moment while they stay open.
        const up = webDrawers.open || webDrawers.presented;
        if (up && root.barCovered) {
            if (root.panelLifted || root.barLifted)
                return;
            root.panelLifted = true;
            root.placeBar(1);
            root.remap();
            return;
        }
        if (!root.panelLifted || up)
            return;
        root.barWithheld = root.barCovered;
        root.panelLifted = false;
        root.syncBar();
    }

    // The overlay layer stays above fullscreen windows.
    surfaceLayer: root.barLifted || root.panelLifted ? WlrLayer.Overlay : WlrLayer.Top
    onBarPeekingChanged: {
        root._barPeekHovered = false;
        root.syncBar();
    }
    onBarHiddenChanged: root.syncBar()
    onBarCoveredChanged: {
        // A window that turns fullscreen while a panel is open hides that panel.
        if (root.barCovered && webDrawers.open && !root.panelLifted)
            WebPanels.hide();
        root.syncBar();
        root.syncPanel();
    }
    onBarPeekMonitorChanged: root.syncBar()

    Connections {
        target: HyprlandService

        function onCoverageKnownChanged(): void {
            root.syncBar();
        }
    }

    NumberAnimation {
        id: barSlideAnimation

        target: root
        property: "barSlide"
        duration: Theme.liquidMotionDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: UiMetrics.motionCurve
        onFinished: {
            if (!root.barLifted || root.barPeeking || root.barSlide < 1)
                return;
            // A panel that opened meanwhile keeps the surface where it is.
            root.panelLifted = root.barCovered && (webDrawers.open || webDrawers.presented);
            root.barWithheld = root.barCovered && !root.panelLifted;
            root.barLifted = false;
        }
    }

    contactY: Theme.barSolid ? root.barHeight : 0
    fullScreenInput: webDrawers.open || root.barDrawers.some(drawer => drawer.dismissal.capturesOutside)
    readonly property var barDrawers: [indicatorDrawers, notificationDrawer, workspacePreview]
    maxShapes: 8 - (LiquidRegistry.modalActiveFor(root.monitorName) ? 1 : 0) - (osdPresented ? 1 : 0)
    maxInputRegions: maxShapes
    property var paintedOccluders: []
    readonly property var barOccluders: {
        const overBar = shape => shape.z > bar.z && shape.y < root.barHeight && shape.y + shape.height > 0;
        return root.paintedOccluders.filter(overBar);
    }

    function barControlOccluded(item: var): bool {
        if (!item)
            return false;
        const itemWidth = item.width;
        const itemHeight = item.height;
        const origin = item.mapToItem(root.contentItem, 0, 0);
        return LiquidBarGeometry.covered(Qt.rect(origin.x, origin.y, itemWidth, itemHeight), root.barOccluders);
    }

    function updateOccluders(): void {
        const next = root.fieldShapes.filter(shape => shape !== bar);
        const current = root.paintedOccluders;
        if (next.length !== current.length || next.some((shape, index) => shape !== current[index]))
            root.paintedOccluders = next;
    }

    onFieldShapesChanged: root.updateOccluders()
    onBarOccludersChanged: occlusionToggle.restart()
    onWebOccludersChanged: occlusionToggle.restart()
    Component.onCompleted: {
        root.updateOccluders();
        root.placeBar(root.barHidden ? 1 : 0);
    }

    // Layer changes during shape discovery can recurse through the item tree.
    Timer {
        id: occlusionToggle
        interval: 0
        onTriggered: {
            bar.layer.enabled = root.barOccluders.length > 0;
            webDrawers.layer.enabled = root.webOccluders.length > 0;
        }
    }

    LiquidShape {
        id: bar

        objectName: "bar"
        visible: root.barShown
        x: 0
        y: root.barSlideOffset
        // Drawers attach below a solid bar, so it stays above every shape and
        // its controls are never covered. Over a transparent bar, shapes that
        // reach the screen edge cover the controls beneath them.
        z: Theme.barSolid ? 1000000 : 0
        width: root.width
        height: root.barHeight
        radius: 0
        filled: Theme.barSolid
        acceptsInput: true
        attachment: LiquidShape.Attachment.IsBar
        // Painted past the screen, so only its lower edge can be seen moving.
        shapeRect: Qt.rect(-64, y - 64, width + 128, height + 64)
        inputRect: Qt.rect(x, y, width, height)
        // The bar meets the side edges at the display's own corner radius.
        edgeJoinRadius: ScreenShape.radius
        layer.enabled: false
        layer.effect: LiquidBarMask {
            shapes: root.barOccluders
            sceneSize: Qt.vector2d(root.width, root.height)
            screenRadii: Qt.vector4d(ScreenShape.radius, ScreenShape.radius, ScreenShape.radius, ScreenShape.radius)
            screenBleed: ScreenShape.fieldBleed
        }

        HoverHandler {
            id: barHover
        }

        HoverHandler {
            enabled: root.barPeeking
            onHoveredChanged: {
                if (hovered)
                    root._barPeekHovered = true;
                else if (root._barPeekHovered)
                    root.barPeekEnded();
            }
        }

        Workspaces {
            id: workspaceRow

            enabled: !root.barControlOccluded(workspaceRow)
            screen: root.screen
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            onCurrentActivated: touch => workspacePreview.toggleFromPointer(touch)
        }

        Clock {
            anchors.centerIn: parent
            height: parent.height
            visible: Theme.clockVisible
            interactive: NotificationService.enabled
            indicator: NotificationService.enabled && Theme.notificationIndicator && NotificationService.unseen
            onActivated: touch => notificationDrawer.toggleCenter(touch)
        }

        StatusIcons {
            id: statusIcons
            drawer: indicatorDrawers
            enabled: !root.barControlOccluded(statusIcons)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    // The corner strips are windows of their own and can appear later than the
    // bar, so the bar brings its own corners.
    Repeater {
        model: [ScreenCornerMask.TopLeft, ScreenCornerMask.TopRight]

        delegate: ScreenCornerMask {
            required property int modelData
            x: modelData === ScreenCornerMask.TopRight ? parent.width - width : 0
            width: ScreenShape.radius
            height: ScreenShape.radius
            radius: ScreenShape.radius
            corner: modelData
            color: Theme.corner
            visible: ScreenShape.radius > 0 && !root.barCovered
        }
    }

    // The bar's drawers close each other.
    IndicatorDrawers {
        id: indicatorDrawers
        triggerHovered: barHover.hovered
        triggers: statusIcons
        onOpenChanged: {
            if (!open)
                return;
            notificationDrawer.centerOpen = false;
            workspacePreview.hide();
            WebPanels.hide();
        }
    }

    NotificationDrawer {
        id: notificationDrawer
        monitorName: root.monitorName
        triggerHovered: barHover.hovered
        onCenterOpenChanged: {
            if (!centerOpen)
                return;
            indicatorDrawers.hide();
            workspacePreview.hide();
            WebPanels.hide();
        }
    }

    // Where a workspace's picture grows, above the panels and below the bar. It is
    // the area windows can use, which a hidden bar leaves to them.
    Item {
        id: workspaceStage
        z: 999999
        y: root.barHidden ? 0 : root.barHeight
        width: root.width
        height: root.height - y
    }

    // Where the workspace being left stays in view, below the panels. LiquidSurface
    // paints their surfaces at -1000, so this lies deeper and hides none of them.
    Item {
        id: workspaceCover
        z: -1001
        anchors.fill: workspaceStage
    }

    WorkspacePreview {
        id: workspacePreview
        triggerHovered: barHover.hovered
        triggers: workspaceRow
        stage: workspaceStage
        cover: workspaceCover
        onOpenChanged: {
            if (!open)
                return;
            indicatorDrawers.hide();
            notificationDrawer.centerOpen = false;
            WebPanels.hide();
        }
    }

    // Whether `shape` is painted over a web panel. A page is cut out there.
    function overWebPanel(shape: var): bool {
        if (webDrawers.drawers.includes(shape))
            return false;
        return webDrawers.drawers.some(drawer => drawer.presented && LiquidGeometry.overlap(shape, drawer.currentRect));
    }

    readonly property var webOccluders: {
        return webDrawers.presented ? root.paintedOccluders.filter(shape => root.overWebPanel(shape)) : [];
    }

    WebDrawers {
        id: webDrawers

        // Below the bar's drawers, which are at 100 and above.
        z: 50
        monitorName: root.monitorName
        barEdge: root.contactY > 0 && root.barShown ? root.contactY : 0
        layer.enabled: false
        layer.effect: LiquidBarMask {
            shapes: root.webOccluders
            sceneSize: Qt.vector2d(root.width, root.height)
            screenRadii: Qt.vector4d(ScreenShape.radius, ScreenShape.radius, ScreenShape.radius, ScreenShape.radius)
            screenBleed: ScreenShape.fieldBleed
        }
        onPresentedChanged: root.syncPanel()
        onOpenChanged: {
            root.syncPanel();
            if (!open)
                return;
            indicatorDrawers.hide();
            notificationDrawer.centerOpen = false;
            workspacePreview.hide();
        }
    }

    // Input outside the drawers while one takes it across the screen: a tap or
    // click closes that drawer, or ends the typing in a popup, and reaches
    // nothing else.
    MouseArea {
        z: -1
        anchors.fill: parent
        enabled: root.fullScreenInput
        hoverEnabled: true
        onPositionChanged: mouse => {
            for (const drawer of root.barDrawers)
                drawer.dismissal.pointerMoved(Qt.point(mouse.x, mouse.y));
        }
        onPressed: mouse => {
            const capturing = root.barDrawers.filter(drawer => drawer.dismissal.capturesOutside);
            const position = Qt.point(mouse.x, mouse.y);
            const overDrawer = webDrawers.covers(position) || capturing.some(drawer => drawer.covers(position));
            mouse.accepted = !overDrawer && mouse.y >= bar.y + bar.height;
            if (!mouse.accepted)
                return;
            WebPanels.hide();
            for (const drawer of capturing.filter(drawer => drawer.dismissal.clickCloses || drawer.typing)) {
                if (drawer === notificationDrawer)
                    notificationDrawer.dismiss();
                else
                    drawer.hide();
            }
        }
    }
}
