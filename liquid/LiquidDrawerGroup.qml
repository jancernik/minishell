pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme

// A single painted drawer with mutually exclusive, independently sized panes.
// Panes with an order the user can see change with a short slide towards the
// new pane's trigger. Fade is for panes without one.
LiquidDrawer {
    id: root

    enum ContentTransition {
        Slide,
        Fade
    }

    default property alias panes: paneHost.data

    property string selectedPaneId: ""
    property int contentTransition: LiquidDrawerGroup.ContentTransition.Slide
    readonly property string activePaneId: root._activePane?.paneId ?? ""
    readonly property bool contentSwitching: root._pages.some(pane => pane.moving)
    readonly property int slideDirection: root._slideDirection
    readonly property bool pointerInside: surfaceHover.hovered
    // Where the pointer was last seen over the drawer, in scene coordinates.
    property point lastPointer: Qt.point(NaN, NaN)
    // A text field in the open drawer has the keyboard. The drawer then stays
    // open and keeps the keyboard, wherever the pointer goes.
    readonly property bool typing: {
        const item = root.Window.activeFocusItem;
        return root.open && item instanceof TextInput && root.contains(item);
    }

    // Ends the typing and gives the keyboard back to the window below, while
    // the drawer stays open.
    function releaseKeyboard(): void {
        root.forceActiveFocus();
        root.wantsKeyboardFocus = false;
        keyboardRelease.restart();
    }

    function covers(position: point): bool {
        const area = root.currentRect;
        const acrossX = position.x >= area.x && position.x < area.x + area.width;
        return acrossX && position.y >= area.y && position.y < area.y + area.height;
    }

    function contains(item: Item): bool {
        for (let parent = item; parent; parent = parent.parent) {
            if (parent === root)
                return true;
        }
        return false;
    }

    readonly property var _pages: {
        const isPane = child => child.isLiquidDrawerPane === true && child.paneId !== "";
        return paneHost.children.filter(isPane);
    }
    property var _activePane: null
    property int _pendingTransition: -1
    property int _slideDirection: 0
    property real _lastTriggerX: NaN
    property real _pendingTriggerX: NaN
    property string _duplicateSignature: ""
    property bool _ready: false
    readonly property bool _centered: (root.alignment & Qt.AlignHCenter) !== 0 && root._alongX
    property bool _centering: false
    // The middle of the moving frame, measured from the panes' left edge.
    readonly property real _middle: {
        const frame = root.currentRect;
        return frame.x + frame.width / 2 - root.contentRect.x - root._contentShift.x;
    }

    placementValid: sceneWidth > 0 && sceneHeight > 0 && _activePane !== null
    // A resize keeps input. Sliding between panes holds it until the slide ends.
    acceptsContentInput: settled && !contentSwitching
    contentWidth: _activePane ? requestedWidth(_activePane) : 0
    contentHeight: _activePane ? requestedHeight(_activePane) : 0
    // Emerges from, and returns into, the trigger of the pane last shown.
    emergeFrom: _lastTriggerX
    // A pane switch eases the frame, and a pane growing by itself moves it along.
    followsContentSteps: !contentSwitching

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

    // Shows the active pane alone, at rest.
    function settleContent(shown: bool): void {
        for (const pane of root._pages)
            pane.rest(shown && pane === root._activePane);
    }

    // Panes of a centered drawer change size around the middle of the frame, so
    // a switch grows or shrinks both sides alike.
    function centerPanes(): void {
        for (const pane of root._pages)
            pane.inset = root._centering ? root._middle - pane.width / 2 : 0;
    }

    function finishCentering(): void {
        if (root.settled && !root.contentSwitching)
            root._centering = false;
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
        const animate = old !== null && root.presented && root.duration > 0 && !Config.applyingValues;
        root._activePane = next;
        root._lastTriggerX = nextX;
        root._slideDirection = old ? root.selectionDirection(old, next, oldX, nextX) : 0;
        root.resolveContentSize();
        next.width = root.resolvedContentWidth;
        next.height = root.resolvedContentHeight;

        if (!animate) {
            root.settleContent(root.presented);
            return;
        }

        const width = root.resolvedContentWidth;
        const slides = transition === LiquidDrawerGroup.ContentTransition.Slide;
        const distance = slides ? root._slideDirection * Math.min(width / 2, 48, Math.max(24, 0.14 * width)) : 0;
        const time = Math.min(root.duration, UiMetrics.layoutDuration);
        old.slide(0, -distance, 0, time);
        next.slide(distance, 0, 1, time);
        root._centering = root._centered;
        root.centerPanes();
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

    on_MiddleChanged: root.centerPanes()
    on_CenteringChanged: root.centerPanes()
    onSettledChanged: root.finishCentering()
    onContentSwitchingChanged: root.finishCentering()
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
            root._centering = false;
            root.settleContent(false);
        } else if (root.phase === LiquidContainer.Phase.Preparing) {
            root.settleContent(true);
        }
    }
    onDurationChanged: {
        if (root.duration <= 0)
            root.settleContent(root.presented);
    }
    on_PagesChanged: {
        if (!root._ready)
            return;
        root.warnDuplicatePanes();
        if (!root._activePane || root._pages.indexOf(root._activePane) < 0) {
            root._activePane?.rest(false);
            root._activePane = null;
            root.settleContent(false);
            root.activateSelectedPane();
        }
    }
    Component.onCompleted: {
        root._ready = true;
        root.warnDuplicatePanes();
        root.activateSelectedPane();
    }

    Timer {
        id: keyboardRelease
        interval: 100
        onTriggered: root.wantsKeyboardFocus = true
    }

    HoverHandler {
        id: surfaceHover
        parent: root
        onPointChanged: {
            const position = point.scenePosition;
            if (hovered && root.covers(position))
                root.lastPointer = Qt.point(position.x, position.y);
        }
    }

    Item {
        id: paneHost
        objectName: "pane-host"

        width: root.resolvedContentWidth
        height: root.resolvedContentHeight
    }
}
