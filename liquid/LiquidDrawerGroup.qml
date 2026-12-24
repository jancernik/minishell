pragma ComponentBehavior: Bound

import QtQuick
import qs.services

// A single painted drawer with mutually exclusive, independently sized panes.
LiquidDrawer {
    id: root

    enum ContentTransition {
        Slide,
        Fade,
        ScrollDown,
        ScrollUp
    }

    default property alias panes: paneHost.data

    property string selectedPaneId: ""
    property int contentSlideAxis: Qt.Horizontal
    property int contentTransition: LiquidDrawerGroup.ContentTransition.Slide
    readonly property string activePaneId: root._activePane?.paneId ?? ""
    readonly property bool contentSwitching: root._contentSwitching
    readonly property int slideDirection: root._slideDirection
    readonly property bool pointerInside: surfaceHover.hovered

    readonly property var _pages: {
        const isPane = child => child.isLiquidDrawerPane === true && child.paneId !== "";
        return paneHost.children.filter(isPane);
    }
    property var _activePane: null
    property var _outgoingPane: null
    property bool _contentSwitching: false
    property bool _interrupting: false
    property int _pendingTransition: -1
    property int _switchTransition: LiquidDrawerGroup.ContentTransition.Slide
    property bool _keepClipped: false
    readonly property bool _scrollDown: _switchTransition === LiquidDrawerGroup.ContentTransition.ScrollDown
    readonly property bool _scrollUp: _switchTransition === LiquidDrawerGroup.ContentTransition.ScrollUp
    readonly property bool _scrolling: _scrollDown || _scrollUp
    readonly property int _scrollSign: _scrollUp ? -1 : 1
    readonly property bool _clipPanes: _contentSwitching && (_scrolling || _keepClipped)
    readonly property string _motionProperty: _scrolling || _verticalSlide ? "y" : "x"
    readonly property int _motionEasing: _scrolling ? Easing.InOutCubic : Easing.OutCubic
    readonly property int _switchDuration: Math.min(duration, 260)
    readonly property int _opacityDuration: _scrolling ? 0 : _switchDuration
    property int _slideDirection: 0
    readonly property bool _verticalSlide: contentSlideAxis === Qt.Vertical
    property real _lastTriggerX: NaN
    property real _pendingTriggerX: NaN
    property real _slideDistance: 0
    property real _outgoingOpacityAtSwitch: 1
    property string _duplicateSignature: ""
    property bool _ready: false

    placementValid: sceneWidth > 0 && sceneHeight > 0 && _activePane !== null
    // A resize keeps input. Sliding between panes holds it until the slide ends.
    acceptsContentInput: settled && !_contentSwitching
    contentWidth: _activePane ? requestedWidth(_activePane) : 0
    contentHeight: _activePane ? requestedHeight(_activePane) : 0
    clipToTarget: false
    // Emerges from, and returns into, the trigger of the pane last shown.
    emergeFrom: _lastTriggerX
    // A pane switch eases the frame, and a pane growing by itself moves it along.
    followsContentSteps: !_contentSwitching

    function requestedWidth(pane: var): real {
        return pane.paneWidth > 0 ? pane.paneWidth : pane.implicitWidth;
    }

    function requestedHeight(pane: var): real {
        return pane.paneHeight > 0 ? pane.paneHeight : pane.implicitHeight;
    }

    function paneFor(paneId: string): var {
        return root._pages.find(pane => pane.paneId === paneId) ?? null;
    }

    function showPane(paneId: string, triggerX = NaN, transition = root.contentTransition): bool {
        const pane = root.paneFor(paneId);
        if (pane === null) {
            console.warn("Liquid drawer pane not found: " + paneId);
            return false;
        }
        root._pendingTriggerX = triggerX;
        root._pendingTransition = transition;
        if (root.selectedPaneId !== paneId)
            root.selectedPaneId = paneId;
        else
            root.activateSelectedPane();
        root.show();
        return true;
    }

    function selectionDirection(oldPane: var, nextPane: var, oldX: real, nextX: real): int {
        if (Number.isFinite(oldX) && Number.isFinite(nextX) && oldX !== nextX)
            return nextX > oldX ? 1 : -1;
        return root._pages.indexOf(nextPane) > root._pages.indexOf(oldPane) ? 1 : -1;
    }

    function resetPane(pane: var, show: bool): void {
        if (!pane)
            return;
        pane.x = 0;
        pane.y = 0;
        pane.opacity = 1;
        pane.visible = show;
    }

    function stopContentAnimation(): void {
        root._interrupting = true;
        slideAnimation.stop();
        fadeAnimation.stop();
        root._interrupting = false;
    }

    function settleContent(): void {
        root.stopContentAnimation();
        if (root._outgoingPane && root._outgoingPane !== root._activePane)
            root.resetPane(root._outgoingPane, false);
        root._outgoingPane = null;
        root._contentSwitching = false;
        root._keepClipped = false;
        root.resetPane(root._activePane, root.phase !== LiquidContainer.Phase.Closed);
    }

    function activateSelectedPane(): void {
        const next = root.selectedPaneId ? root.paneFor(root.selectedPaneId) : root._pages[0] ?? null;
        const nextX = Number.isFinite(root._pendingTriggerX) ? root._pendingTriggerX : next?.triggerPosition ?? NaN;
        const transition = root._pendingTransition >= 0 ? root._pendingTransition : root.contentTransition;
        root._pendingTriggerX = NaN;
        root._pendingTransition = -1;
        if (!next) {
            if (root.selectedPaneId)
                console.warn("Liquid drawer pane not found: " + root.selectedPaneId);
            return;
        }
        if (next === root._activePane) {
            if (Number.isFinite(nextX))
                root._lastTriggerX = nextX;
            return;
        }

        const old = root._activePane;
        const oldX = Number.isFinite(root._lastTriggerX) ? root._lastTriggerX : old?.triggerPosition ?? NaN;
        const animate = old !== null && root.presented && root.open && root.duration > 0 && !Config.applyingValues;
        const returning = next === root._outgoingPane;
        const previouslyClipped = root._keepClipped || root._scrolling;
        root.stopContentAnimation();
        root._outgoingOpacityAtSwitch = old?.opacity ?? 1;
        if (root._outgoingPane && !returning)
            root.resetPane(root._outgoingPane, false);
        root._activePane = next;
        root._outgoingPane = animate ? old : null;
        root._contentSwitching = animate;
        root._switchTransition = transition;
        root._keepClipped = animate && previouslyClipped && (old.x !== 0 || old.y !== 0);
        root._lastTriggerX = nextX;
        root._slideDirection = root._verticalSlide ? 1 : old ? root.selectionDirection(old, next, oldX, nextX) : 0;
        root.resolveContentSize();
        next.width = root.resolvedContentWidth;
        next.height = root.resolvedContentHeight;

        if (!animate) {
            root.resetPane(old, false);
            root.resetPane(next, root.open);
            root._keepClipped = false;
            return;
        }

        if (transition === LiquidDrawerGroup.ContentTransition.Fade) {
            next.x = 0;
            next.y = 0;
            next.opacity = 0;
        } else if (root._scrolling) {
            root._slideDistance = Math.max(old.height, next.height);
            next.x = 0;
            next.y = -root._scrollSign * root._slideDistance;
            next.opacity = 1;
        } else {
            const extent = root._verticalSlide ? root.resolvedContentHeight : root.resolvedContentWidth;
            const verticalDistance = Math.min(extent / 2, 24, Math.max(12, 0.25 * extent));
            const horizontalDistance = Math.min(extent / 2, 48, Math.max(24, 0.14 * extent));
            root._slideDistance = root._verticalSlide ? verticalDistance : horizontalDistance;
            if (!returning) {
                if (root._verticalSlide)
                    next.y = root._slideDirection * root._slideDistance;
                else
                    next.x = root._slideDirection * root._slideDistance;
                next.opacity = 0;
            }
        }
        next.visible = true;
        old.visible = true;
        if (transition === LiquidDrawerGroup.ContentTransition.Fade)
            fadeAnimation.start();
        else
            slideAnimation.start();
    }

    function warnDuplicatePanes(): void {
        const seen = new Set();
        const duplicates = new Set();
        for (const pane of root._pages) {
            if (seen.has(pane.paneId))
                duplicates.add(pane.paneId);
            seen.add(pane.paneId);
        }
        const signature = [...duplicates].join("|");
        if (root._duplicateSignature === signature)
            return;
        root._duplicateSignature = signature;
        if (signature)
            console.warn("Liquid drawer has duplicate pane IDs: " + signature + "; the first declaration is used.");
    }

    onSelectedPaneIdChanged: {
        if (root._ready)
            root.activateSelectedPane();
    }
    onResolvedContentWidthChanged: {
        if (root._activePane)
            root._activePane.width = root.resolvedContentWidth;
    }
    onResolvedContentHeightChanged: {
        if (root._activePane)
            root._activePane.height = root.resolvedContentHeight;
    }
    onPhaseChanged: {
        if (root.phase === LiquidContainer.Phase.Closed) {
            root.settleContent();
            root.resetPane(root._activePane, false);
        } else if (root._activePane) {
            root._activePane.visible = true;
        }
    }
    onEffectiveOpenChanged: {
        if (!root.effectiveOpen)
            root.settleContent();
    }
    onDurationChanged: {
        if (root.duration <= 0 && root._contentSwitching)
            root.settleContent();
    }
    onContentSlideAxisChanged: {
        if (root._contentSwitching)
            root.settleContent();
    }
    on_PagesChanged: {
        if (!root._ready)
            return;
        root.warnDuplicatePanes();
        if (!root._activePane || root._pages.indexOf(root._activePane) < 0) {
            const removed = root._activePane;
            root.stopContentAnimation();
            const outgoing = root._outgoingPane;
            if (outgoing && outgoing !== removed && paneHost.children.indexOf(outgoing) >= 0)
                root.resetPane(root._outgoingPane, false);
            root._outgoingPane = null;
            root._contentSwitching = false;
            root._keepClipped = false;
            if (removed && paneHost.children.indexOf(removed) >= 0)
                root.resetPane(removed, false);
            root._activePane = null;
            root.activateSelectedPane();
        }
    }
    Component.onCompleted: {
        root._ready = true;
        root.warnDuplicatePanes();
        root.activateSelectedPane();
    }

    HoverHandler {
        id: surfaceHover
        parent: root
    }

    Item {
        id: paneHost
        objectName: "pane-host"

        width: Math.max(root.resolvedContentWidth, root._outgoingPane?.width ?? 0)
        height: root.resolvedContentHeight
        clip: root._clipPanes
    }

    ParallelAnimation {
        id: slideAnimation

        onFinished: {
            if (!root._interrupting)
                root.settleContent();
        }

        NumberAnimation {
            target: root._outgoingPane
            property: root._motionProperty
            to: root._scrolling ? root._scrollSign * root._slideDistance : -root._slideDirection * root._slideDistance
            duration: root._switchDuration
            easing.type: root._motionEasing
        }
        NumberAnimation {
            target: root._outgoingPane
            property: "opacity"
            to: root._scrolling ? root._outgoingOpacityAtSwitch : 0
            duration: root._opacityDuration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root._activePane
            property: root._motionProperty
            to: 0
            duration: root._switchDuration
            easing.type: root._motionEasing
        }
        NumberAnimation {
            target: root._activePane
            property: "opacity"
            to: 1
            duration: root._opacityDuration
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: fadeAnimation

        onFinished: {
            if (!root._interrupting)
                root.settleContent();
        }

        NumberAnimation {
            target: root._outgoingPane
            property: "opacity"
            to: 0
            duration: root._switchDuration
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: root._activePane
            property: "opacity"
            to: 1
            duration: root._switchDuration
            easing.type: Easing.OutCubic
        }
    }
}
