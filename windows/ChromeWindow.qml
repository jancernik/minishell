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
    readonly property bool barPeekRequested: root.barPeekMonitor !== "" && root.barPeekMonitor === root.monitorName
    // A peek only lifts a bar that is out of view.
    readonly property bool barPeeking: root.barPeekRequested && (root.barHidden || root.barCovered)
    // Set while the bar is above windows, through the slide out after a peek.
    property bool barLifted: false
    // Fraction of the bar and its edge corners moved above the screen.
    property real barSlide: 0
    readonly property bool barShown: root.barSlide < 1
    readonly property real barSlideOffset: -root.barSlide * (Theme.barHeight + ScreenShape.radius)
    property bool _barPeekHovered: false
    // Set while a critical notification shows over a fullscreen window, until
    // its drawer has closed. The bar stays out of view meanwhile.
    property bool notificationLifted: false
    readonly property bool barHeldDown: (root.notificationLifted || notificationReturn.running) && !root.barLifted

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

    function endRedundantPeek(): void {
        if (root.barPeekRequested && !root.barPeeking && HyprlandService.coverageKnown)
            root.barPeekEnded();
    }

    // Moves the bar to where hidden, peeking and covered put it. Under a
    // fullscreen window the bar is out of view on the top layer, so it moves
    // there without animating.
    function syncBar(): void {
        if (root.barPeeking) {
            barReturn.stop();
            if (!root.barLifted) {
                if (root.barCovered)
                    root.placeBar(1);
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
        if (barReturn.running) {
            if (root.barHidden) {
                barReturn.stop();
            } else if (!root.barCovered) {
                barReturn.stop();
                root.slideBar(0);
            }
            return;
        }
        if (root.barCovered)
            root.placeBar(root.barHidden ? 1 : 0);
        else
            root.slideBar(root.barHidden ? 1 : 0);
    }

    // The overlay layer stays above fullscreen windows.
    surfaceLayer: root.barLifted || root.notificationLifted ? WlrLayer.Overlay : WlrLayer.Top
    onBarPeekingChanged: {
        root._barPeekHovered = false;
        root.syncBar();
    }
    onBarHiddenChanged: root.syncBar()
    onBarCoveredChanged: root.syncBar()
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
            root.barLifted = false;
            if (!root.barHidden)
                barReturn.restart();
        }
    }

    // Hyprland still shows the surface briefly after it leaves the overlay
    // layer, even over a fullscreen window, so the bar stays out of view
    // until that has passed.
    Timer {
        id: barReturn
        interval: 600
        onTriggered: {
            if (!root.barHidden)
                root.placeBar(0);
        }
    }

    fullScreenInput: indicatorDrawers.capturesOutside || notificationDrawer.capturesOutside
    maxShapes: 8 - (LiquidRegistry.modalActiveFor(root.monitorName) ? 1 : 0) - (osdPresented ? 1 : 0)
    maxInputRegions: maxShapes
    property var paintedOccluders: []
    readonly property var barOccluders: {
        const overBar = shape => shape.z > bar.z && shape.y < Theme.barHeight && shape.y + shape.height > 0;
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
    Component.onCompleted: {
        root.updateOccluders();
        root.placeBar(root.barHidden ? 1 : 0);
    }

    // Layer changes during shape discovery can recurse through the item tree.
    Timer {
        id: occlusionToggle
        interval: 0
        onTriggered: bar.layer.enabled = root.barOccluders.length > 0
    }

    component BarEdgeCorner: ScreenCornerMask {
        z: -1
        y: Theme.barHeight + root.barSlideOffset
        overlap: 2
        width: ScreenShape.radius
        height: ScreenShape.radius
        visible: Theme.barSolid && ScreenShape.radius > 0 && root.barShown && !root.barHeldDown
        radius: ScreenShape.radius
        color: Theme.liquidColor
    }

    BarEdgeCorner {
        x: 0
        corner: ScreenCornerMask.TopLeft
    }

    BarEdgeCorner {
        x: root.width - width
        corner: ScreenCornerMask.TopRight
    }

    LiquidShape {
        id: bar

        objectName: "bar"
        visible: root.barShown && !root.barHeldDown
        x: 0
        y: root.barSlideOffset
        // Drawers attach below a solid bar, so it stays above every shape and
        // its controls are never covered. Over a transparent bar, shapes that
        // reach the screen edge cover the controls beneath them.
        z: Theme.barSolid ? 1000000 : 0
        width: root.width
        height: Theme.barHeight
        radius: 0
        filled: Theme.barSolid
        joinsScreenEdges: false
        acceptsInput: true
        deformScale: 0
        layer.enabled: false
        layer.effect: LiquidBarMask {
            shapes: root.barOccluders
            sceneSize: Qt.vector2d(root.width, root.height)
            smoothing: Theme.morphRadius
            screenRadii: Qt.vector4d(ScreenShape.radius, ScreenShape.radius, ScreenShape.radius, ScreenShape.radius)
            screenBleed: ScreenShape.fieldBleed
        }

        // The field paints the bar under every item, so drawer content passing
        // behind a solid bar would show through. This matching fill hides it.
        Rectangle {
            anchors.fill: parent
            visible: Theme.barSolid
            color: Theme.liquidColor
            topLeftRadius: ScreenShape.radius
            topRightRadius: ScreenShape.radius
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

    // The indicator drawer and the notification center close each other.
    IndicatorDrawers {
        id: indicatorDrawers
        triggerHovered: barHover.hovered
        triggers: statusIcons
        onOpenChanged: {
            if (open)
                notificationDrawer.centerOpen = false;
        }
    }

    NotificationDrawer {
        id: notificationDrawer
        monitorName: root.monitorName
        triggerHovered: barHover.hovered
        barAttached: Theme.barSolid && !root.barHeldDown
        onCenterOpenChanged: {
            if (centerOpen)
                indicatorDrawers.hide();
        }
        onOverFullscreenChanged: {
            if (overFullscreen)
                root.notificationLifted = true;
        }
        onClosed: {
            if (!root.notificationLifted)
                return;
            root.notificationLifted = false;
            notificationReturn.restart();
        }
    }

    // Hyprland still shows the surface briefly after it leaves the overlay
    // layer, so the bar returns once that has passed.
    Timer {
        id: notificationReturn
        interval: 600
    }

    // A tap or click outside a drawer opened by touch or from the keyboard
    // closes it, and nothing else gets it. Moving the pointer hands a
    // keyboard-opened drawer back to the pointer.
    MouseArea {
        readonly property var drawers: [indicatorDrawers, notificationDrawer]
        property point origin: Qt.point(NaN, NaN)

        function over(drawer: var, x: real, y: real): bool {
            const area = drawer.currentRect;
            return x >= area.x && x < area.x + area.width && y >= area.y && y < area.y + area.height;
        }

        z: -1
        anchors.fill: parent
        enabled: root.fullScreenInput
        hoverEnabled: true
        onEnabledChanged: origin = Qt.point(NaN, NaN)
        onPositionChanged: mouse => {
            if (isNaN(origin.x)) {
                origin = Qt.point(mouse.x, mouse.y);
            } else if (Math.abs(mouse.x - origin.x) + Math.abs(mouse.y - origin.y) > 4) {
                for (const drawer of drawers)
                    drawer.keyboardOpened = false;
            }
        }
        onPressed: mouse => {
            const capturing = drawers.filter(drawer => drawer.capturesOutside);
            const overDrawer = capturing.some(drawer => over(drawer, mouse.x, mouse.y));
            mouse.accepted = !overDrawer && mouse.y >= bar.y + bar.height;
            if (!mouse.accepted)
                return;
            for (const drawer of capturing) {
                if (drawer === notificationDrawer)
                    notificationDrawer.centerOpen = false;
                else
                    drawer.hide();
            }
        }
    }
}
