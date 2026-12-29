pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme
import qs.ui
import "LiquidModalGeometry.js" as LiquidModalGeometry

// A per-monitor modal layer. Every host shows the backdrop while any modal is open.
LiquidSurface {
    id: root

    property color backdropColor: Theme.liquidBackdropColor
    property real backdropOpacity: Theme.liquidBackdropOpacity
    property bool backdropBlur: Theme.liquidBackdropBlur
    property int backdropBlurRadius: Theme.liquidBackdropBlurRadius
    property int backdropDuration: {
        if (Theme.liquidBackdropCustomDuration)
            return Theme.liquidBackdropDuration;
        return root.activePresentation?.duration ?? Theme.liquidMotionDuration;
    }
    // Shared progress of the backdrop dimming and blur. It starts once the
    // capture is in place, so the frozen frame replaces the screen at once.
    property real backdropReveal: LiquidRegistry.modalBackdropRequested && root.captureReady ? 1 : 0
    readonly property bool hostActive: LiquidRegistry.anyModalActive
    property bool _captureTimedOut: false
    property bool _focusTaken: false
    readonly property ScreencopyView backdropFrame: backdropCapture.item as ScreencopyView
    // The capture must not contain this surface's content, so content waits for it.
    readonly property bool captureReady: {
        if (!root.backdropBlur || root._captureTimedOut)
            return true;
        return root.backdropFrame?.hasContent ?? false;
    }
    property bool dismissOnOutsideClick: true
    property var pendingPresentation: null
    property var closingPresentation: null
    property bool _windowActive: false

    readonly property var activePresentation: {
        const active = root.presentations.find(p => p.available && (p.open || p.presented));
        return active ?? null;
    }
    readonly property bool requestedOpen: {
        if (root.pendingPresentation !== null)
            return true;
        return root.presentations.some(presentation => presentation.available && presentation.open);
    }

    isModalSurface: true
    modalActive: root._windowActive
    fullScreenInput: LiquidRegistry.anyModalActive
    surfaceNamespace: "minishell-modal"
    surfaceLayer: WlrLayer.Overlay
    // Exclusive focus makes Hyprland withhold pointer input from the other
    // monitors' hosts, so it only takes focus and then relaxes to on demand.
    keyboardFocusMode: {
        if (!root.modalActive || !root.requestedOpen)
            return WlrKeyboardFocus.None;
        return root._focusTaken ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive;
    }
    onModalActiveChanged: {
        root._focusTaken = false;
        if (root.modalActive)
            focusRelax.restart();
    }
    maxShapes: 1
    maxInputRegions: 1
    // With several monitors, unmapping windows that drew the blur stalls Qt's
    // Vulkan renderer for seconds, so with Vulkan, blurring hosts stay mapped,
    // transparent and click-through, while idle. OpenGL unmaps them.
    readonly property bool _keepMapped: root.backdropBlur && String(Quickshell.env("QSG_RHI_BACKEND") ?? "") === "vulkan"
    visible: root.hostActive || root._keepMapped

    function showPresentation(target: var): bool {
        if (!target || !target.available || root.presentations.indexOf(target) < 0)
            return false;
        windowRelease.stop();
        root._windowActive = true;
        if (target === root.closingPresentation) {
            root.closingPresentation = null;
            root.pendingPresentation = null;
            target.show();
            return true;
        }
        const others = root.presentations.filter(presentation => presentation !== target);
        const previous = others.find(presentation => presentation.open || presentation.presented) ?? null;
        if (previous) {
            root.pendingPresentation = target;
            root.closingPresentation = previous;
            previous.hide();
            root.settleClosing();
        } else {
            target.show();
            root.pendingPresentation = null;
        }
        return true;
    }

    function hidePresentation(target: var): void {
        if (root.pendingPresentation === target)
            root.pendingPresentation = null;
        if (target && (target.open || target.presented)) {
            root.closingPresentation = target;
            target.hide();
            root.settleClosing();
        }
    }

    function settleClosing(): void {
        if (root.closingPresentation && !root.closingPresentation.presented) {
            const next = root.pendingPresentation;
            root.closingPresentation = null;
            if (next && next.available)
                next.show();
            root.pendingPresentation = null;
        }
        root.scheduleWindowRelease();
    }

    function dismissPresentation(): void {
        if (root.pendingPresentation)
            root.hidePresentation(root.pendingPresentation);
        if (root.activePresentation)
            root.hidePresentation(root.activePresentation);
    }

    function idle(): bool {
        if (root.pendingPresentation || root.closingPresentation)
            return false;
        return !root.presentations.some(presentation => presentation.open || presentation.presented);
    }

    function scheduleWindowRelease(): void {
        if (root.idle())
            windowRelease.restart();
    }

    // Keeps the layer mapped until input and close callbacks have completed.
    Timer {
        id: windowRelease
        interval: 50
        onTriggered: {
            if (root.idle())
                root._windowActive = false;
        }
    }

    Behavior on backdropReveal {
        enabled: !Config.applyingValues
        NumberAnimation {
            duration: root.backdropDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: UiMetrics.motionCurve
        }
    }

    onHostActiveChanged: {
        if (!root.hostActive)
            root._captureTimedOut = false;
    }

    Binding {
        target: root.contentItem
        property: "opacity"
        value: root.captureReady ? 1 : 0
    }

    // A still frame of the screen, captured once per activation. A live capture
    // would include this surface.
    Loader {
        id: backdropCapture

        z: -1102
        anchors.fill: parent
        active: root.hostActive && root.backdropBlur
        sourceComponent: ScreencopyView {
            // Quickshell's screen type is a QObject, which qmllint 6.12 does not see.
            captureSource: root.screen // qmllint disable incompatible-type
            live: false
        }
    }

    Timer {
        id: focusRelax
        interval: 100
        onTriggered: root._focusTaken = root.modalActive
    }

    // A failed capture leaves the plain backdrop.
    Timer {
        interval: 250
        running: root.hostActive && root.backdropBlur && !root.captureReady
        onTriggered: root._captureTimedOut = true
    }

    LiquidBackdropBlur {
        z: -1101
        anchors.fill: parent
        visible: root.backdropFrame !== null && root.backdropReveal > 0
        source: root.backdropFrame
        radius: root.backdropBlurRadius * root.backdropReveal
        // The half-resolution blur is softer than the frame even at radius zero.
        opacity: Math.min(1, root.backdropReveal * 8)
    }

    Rectangle {
        id: backdrop

        z: -1100
        anchors.fill: parent
        color: root.backdropColor
        opacity: Math.max(0, Math.min(1, root.backdropOpacity)) * root.backdropReveal
    }

    MouseArea {
        z: -1099
        anchors.fill: parent
        enabled: root.fullScreenInput
        acceptedButtons: Qt.AllButtons

        onClicked: mouse => {
            const current = root.activePresentation;
            if (!current || LiquidModalGeometry.outside(current.currentRect, mouse.x, mouse.y))
                LiquidRegistry.dismissModals(true);
        }
    }

    onRequestedOpenChanged: {
        if (root.requestedOpen) {
            windowRelease.stop();
            root._windowActive = true;
        } else {
            root.settleClosing();
        }
    }
    onActivePresentationChanged: Qt.callLater(root.settleClosing)
    onFieldShapesChanged: Qt.callLater(root.settleClosing)

    Connections {
        target: root.closingPresentation
        ignoreUnknownSignals: true

        function onClosed(): void {
            root.settleClosing();
        }
    }

    Shortcut {
        sequences: [StandardKey.Cancel]
        enabled: root.modalActive
        onActivated: LiquidRegistry.dismissModals()
    }

    component Corner: ScreenCornerMask {
        z: 100000
        width: ScreenShape.radius
        height: ScreenShape.radius
        radius: ScreenShape.radius
        color: Theme.corner
        visible: root.fullScreenInput && ScreenShape.radius > 0
    }

    Corner {
        anchors.top: parent.top
        anchors.left: parent.left
        corner: ScreenCornerMask.TopLeft
    }

    Corner {
        anchors.top: parent.top
        anchors.right: parent.right
        corner: ScreenCornerMask.TopRight
    }

    Corner {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        corner: ScreenCornerMask.BottomRight
    }

    Corner {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        corner: ScreenCornerMask.BottomLeft
    }
}
