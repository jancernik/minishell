pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import "LiquidGeometry.js" as LiquidGeometry
import "PanelMotion.js" as PanelMotion

// Opens, resizes and closes a panel attached to an edge, gates its input and
// keeps its content at its final place. Its motion, outline and content fade
// come from PanelMotion.js. LiquidDrawer provides the placement.
LiquidShape {
    id: root

    enum Phase {
        Closed,
        Preparing,
        Opening,
        Open,
        Switching,
        Closing
    }

    default property alias content: contentItem.data

    readonly property bool isLiquidContainer: true

    property string presentationId: ""
    property bool open: false
    property bool available: true
    property bool placementValid: true
    // The surface takes keyboard focus on demand while this is presented.
    property bool wantsKeyboardFocus: false
    // While set too, the surface takes keyboard focus exclusively, so a
    // presentation opened from the keyboard gets keys without a click.
    property bool grabsKeyboard: false
    // While set, closing gives up all input at once but leaves the panel in view.
    // Clearing it lets the panel close, and vanish() removes it without motion.
    property bool lingers: false
    readonly property bool lingering: lingers && presented && !effectiveOpen

    // The attached edge as a LiquidDrawer.Edge, and the position of the line
    // the panel is attached to: the screen edge, or the bar's edge.
    property int edge: 0
    property real contactLine: targetRect.y
    // Sides that rest against a screen edge or the bar and never move.
    property bool startHeld: false
    property bool endHeld: false
    // Hanging from the bar, the panel moves the bar's edge a little.
    property bool onBar: false
    // Beside the bar, the panel's attached edge starts from the bar's corner.
    property bool besideBar: false

    // The open frame. It may bleed past the screen while content stays inside.
    property rect targetRect: Qt.rect(0, 0, resolvedContentWidth, resolvedContentHeight)
    property rect contentRect: targetRect
    // Flat on the attached line where the panel starts and ends its motion.
    property rect closedRect: LiquidGeometry.drawerClosed(edge, targetRect, contactLine, NaN, 100000, false, false)

    // -1 opts an axis into implicit content sizing.
    property real contentWidth: -1
    property real contentHeight: -1
    property real minimumContentWidth: 1
    property real minimumContentHeight: 1
    property real maximumContentWidth: 100000
    property real maximumContentHeight: 100000
    property real fallbackContentWidth: 320
    property real fallbackContentHeight: 240
    property real boundsMargin: 0
    property bool followImplicitSize: false
    // Small, rapid size changes move the frame without its own easing.
    property bool followsContentSteps: false
    // Set while the attached line moves on its own. The panel then goes with it.
    property bool carried: false

    // Pace of the panel springs, as PanelMotion.nominalDuration. 0 disables motion.
    property int duration: Theme.liquidMotionDuration

    property int stackOrder: 0
    property bool autoRaise: true
    property var liquidSurface: null

    readonly property bool effectiveOpen: open && available && placementValid
    readonly property int phase: root._phase
    readonly property bool presented: phase !== LiquidContainer.Phase.Closed
    readonly property bool transitioning: phase !== LiquidContainer.Phase.Closed && phase !== LiquidContainer.Phase.Open
    readonly property bool interactive: phase === LiquidContainer.Phase.Open
    // Pointer input reaches the content only while this holds: once open,
    // including while an open frame resizes. Content stays enabled throughout,
    // so controls keep their look while the frame moves.
    property bool acceptsContentInput: settled
    // Open, resizing, or opening with readable content, which is at its final
    // place from the start.
    readonly property bool settled: {
        const Phase = LiquidContainer.Phase;
        return phase === Phase.Open || phase === Phase.Switching || (phase === Phase.Opening && _readable);
    }
    // The visible frame, on the same terms as `targetRect`.
    readonly property rect currentRect: root._frame
    readonly property real resolvedContentWidth: root._resolvedContentWidth
    readonly property real resolvedContentHeight: root._resolvedContentHeight
    readonly property size measuredContentSize: {
        let measuredWidth = 0;
        let measuredHeight = 0;
        for (const child of contentItem.children) {
            // Children report their preferred size, or their actual size without one.
            const preferred = (implicit, actual) => implicit > 0 && Number.isFinite(implicit) ? implicit : actual;
            const childWidth = preferred(child.implicitWidth, child.width);
            const childHeight = preferred(child.implicitHeight, child.height);
            if (Number.isFinite(child.x) && Number.isFinite(childWidth))
                measuredWidth = Math.max(measuredWidth, child.x + childWidth);
            if (Number.isFinite(child.y) && Number.isFinite(childHeight))
                measuredHeight = Math.max(measuredHeight, child.y + childHeight);
        }
        return Qt.size(measuredWidth, measuredHeight);
    }

    property int _phase: LiquidContainer.Phase.Closed
    readonly property var _motion: PanelMotion.create()
    // Written once per frame from `_motion`.
    property rect _frame: Qt.rect(0, 0, 0, 0)
    property point _contentShift: Qt.point(0, 0)
    property real _contentLevel: 0
    readonly property bool _readable: _contentLevel > 0.5
    // Room for the larger of two contents while a resize goes between them.
    property size _viewport: Qt.size(0, 0)
    property point _lastContentOrigin: Qt.point(0, 0)
    property real _lastContact: 0
    property real _resolvedContentWidth: 0
    property real _resolvedContentHeight: 0
    property int _prepareGeneration: 0
    property bool _openingSignalPending: false
    property bool _warnedInvalidSize: false
    property real _lastSwitchTime: 0
    property rect _lastSwitchTarget: Qt.rect(0, 0, 0, 0)
    readonly property bool _instant: duration <= 0 || Config.applyingValues
    // The painted box continues this far behind the attached line, where the
    // bar or the screen edge hides it, so its joins never see its far side.
    readonly property real _hiddenDepth: joinRadius * 2.4 + 64
    // The part of the open frame beyond the attached line.
    readonly property real _bleed: {
        const rectangle = targetRect;
        const thickness = LiquidGeometry.runsAlongX(edge) ? rectangle.height : rectangle.width;
        return thickness - LiquidGeometry.depthFrom(edge, rectangle, contactLine);
    }

    signal opened
    signal closed

    x: _frame.x
    y: _frame.y
    width: _frame.width
    height: _frame.height
    inputRect: _frame
    visible: available && presented
    z: 100 + stackOrder

    acceptsInput: presented && !lingering

    function show(): void {
        if (root.effectiveOpen && root.liquidSurface !== null)
            root.liquidSurface.activatePresentation(root);
        root.open = true;
    }

    function hide(): void {
        root.open = false;
    }

    // Removes a closing panel that something else hides.
    function vanish(): void {
        if (root.phase !== LiquidContainer.Phase.Closing)
            return;
        root.rest(false);
        root.finishClosing();
    }

    function toggle(): void {
        root.open = !root.open;
    }

    function setPhase(next: int): void {
        if (root._phase === next)
            return;

        root._phase = next;
        if (next === LiquidContainer.Phase.Preparing && root.liquidSurface !== null)
            root.liquidSurface.activatePresentation(root);
    }

    function resolveContentSize(): void {
        let requestedWidth = root.contentWidth === -1 ? root.measuredContentSize.width : root.contentWidth;
        let requestedHeight = root.contentHeight === -1 ? root.measuredContentSize.height : root.contentHeight;

        const widthValid = Number.isFinite(requestedWidth) && requestedWidth > 0;
        const heightValid = Number.isFinite(requestedHeight) && requestedHeight > 0;
        if (!widthValid || !heightValid) {
            if (!root._warnedInvalidSize) {
                console.warn("Liquid presentation " + (root.presentationId || "<unnamed>") + " has no usable content size; using its fallback.");
                root._warnedInvalidSize = true;
            }
            requestedWidth = widthValid ? requestedWidth : root.fallbackContentWidth;
            requestedHeight = heightValid ? requestedHeight : root.fallbackContentHeight;
        }

        const sceneWidth = root.liquidSurface?.width ?? root.parent?.width ?? requestedWidth;
        const sceneHeight = root.liquidSurface?.height ?? root.parent?.height ?? requestedHeight;
        const requested = Qt.size(requestedWidth, requestedHeight);
        const minimum = Qt.size(root.minimumContentWidth, root.minimumContentHeight);
        const maximum = Qt.size(root.maximumContentWidth, root.maximumContentHeight);
        const scene = Qt.size(sceneWidth, sceneHeight);
        const size = LiquidGeometry.boundedSize(requested, minimum, maximum, scene, root.boundsMargin);
        root._resolvedContentWidth = size.width;
        root._resolvedContentHeight = size.height;
    }

    function beginPreparing(): void {
        const generation = ++root._prepareGeneration;
        root.setPhase(LiquidContainer.Phase.Preparing);
        root._openingSignalPending = true;

        Qt.callLater(() => {
            if (!root || generation !== root._prepareGeneration || !root.effectiveOpen)
                return;
            root.resolveContentSize();
            root.rest(false);
            Qt.callLater(() => {
                if (root && generation === root._prepareGeneration && root.effectiveOpen)
                    root.beginOpening();
            });
        });
    }

    function beginOpening(): void {
        root._openingSignalPending = true;
        root.setPhase(LiquidContainer.Phase.Opening);
        root.moveTo(root.targetRect, true);
    }

    function beginClosing(): void {
        ++root._prepareGeneration;
        root.setPhase(LiquidContainer.Phase.Closing);
        if (!root.lingers)
            root.moveTo(root.closedRect, false);
    }

    function finishClosing(): void {
        root._openingSignalPending = false;
        root.setPhase(LiquidContainer.Phase.Closed);
        root.closed();
    }

    function sideStart(rectangle: rect): real {
        return LiquidGeometry.runsAlongX(root.edge) ? rectangle.x : rectangle.y;
    }

    function sideEnd(rectangle: rect): real {
        const alongX = LiquidGeometry.runsAlongX(root.edge);
        return alongX ? rectangle.x + rectangle.width : rectangle.y + rectangle.height;
    }

    function depthOf(rectangle: rect): real {
        return LiquidGeometry.depthFrom(root.edge, rectangle, root.contactLine);
    }

    // Puts the panel at its open or closed place without moving there.
    function rest(opened: bool): void {
        motionClock.running = false;
        const rectangle = opened ? root.targetRect : root.closedRect;
        const depth = root.depthOf(root.targetRect);
        PanelMotion.place(root._motion, root.sideStart(rectangle), root.sideEnd(rectangle), depth, opened);
        root._viewport = Qt.size(root.contentRect.width, root.contentRect.height);
        root.trackContent();
        root.publishMotion();
    }

    // Moves on the panel springs, keeping any speed the panel has.
    function moveTo(rectangle: rect, opened: bool): void {
        if (root._instant) {
            root.rest(opened);
            root.completeMotion();
            return;
        }
        const depth = root.depthOf(rectangle);
        PanelMotion.aim(root._motion, root.sideStart(rectangle), root.sideEnd(rectangle), depth, opened);
        root.runMotion();
    }

    function runMotion(): void {
        if (motionClock.running)
            return;
        motionClock.first = true;
        motionClock.running = true;
    }

    // Remembers where the content belongs. When that place or the attached line
    // moves under a visible panel, the panel and its content stay where they
    // are on screen and travel from there.
    function trackContent(): void {
        root._lastContentOrigin = Qt.point(root.contentRect.x, root.contentRect.y);
        root._lastContact = root.contactLine;
    }

    function holdContent(): void {
        const motion = root._motion;
        motion.shiftX += root._lastContentOrigin.x - root.contentRect.x;
        motion.shiftY += root._lastContentOrigin.y - root.contentRect.y;
        const moved = root._lastContact - root.contactLine;
        const away = root.edge === 0 || root.edge === 3;
        motion.travel += away ? moved : -moved;
        root.trackContent();
        root.publishMotion();
    }

    function retarget(): void {
        const Phase = LiquidContainer.Phase;
        const motion = root._motion;
        if (root.phase === Phase.Closed || root.phase === Phase.Preparing) {
            root.trackContent();
            return;
        }
        if (root.carried) {
            root.trackContent();
            if (root.phase === Phase.Open)
                root.rest(true);
            else if (root.phase !== Phase.Closing && root.effectiveOpen)
                root.moveTo(root.targetRect, true);
            root.publishMotion();
            return;
        }
        root.holdContent();
        if (root.phase === Phase.Closing || !root.effectiveOpen)
            return;
        // Until the panel is nearly open, its springs take the new target.
        if (root.phase === Phase.Opening && !motion.near) {
            root.moveTo(root.targetRect, true);
            return;
        }
        root.beginSwitching();
    }

    // An open panel resizes along the controls' layout curve, in step with
    // content that slides to make room.
    function beginSwitching(): void {
        // Content that animates its own size moves the target in small steps
        // every frame. Once the frame is near the target, it follows those
        // steps directly, so it moves with the content.
        const now = Date.now();
        const target = root.targetRect;
        const distance = (a, b) => Math.max(Math.abs(a.width - b.width), Math.abs(a.height - b.height));
        const recent = now - root._lastSwitchTime < 100;
        const smallStep = distance(target, root._lastSwitchTarget) <= 32;
        const near = distance(root._frame, root._lastSwitchTarget) <= 32;
        const following = root.followsContentSteps && recent && smallStep && near;
        root._lastSwitchTime = now;
        root._lastSwitchTarget = target;
        root.setPhase(LiquidContainer.Phase.Switching);
        if (following || root._instant) {
            root.rest(true);
            root.completeMotion();
            return;
        }
        const content = root.contentRect;
        const room = root._viewport;
        root._viewport = Qt.size(Math.max(content.width, room.width), Math.max(content.height, room.height));
        const seconds = Math.min(root.duration, UiMetrics.layoutDuration) / 1000;
        PanelMotion.resize(root._motion, root.sideStart(target), root.sideEnd(target), root.depthOf(target), seconds);
        root.runMotion();
    }

    function completeMotion(): void {
        if (root.phase === LiquidContainer.Phase.Closing) {
            if (!root.lingers)
                root.finishClosing();
            return;
        }

        const emitOpened = root._openingSignalPending;
        root._openingSignalPending = false;
        root._viewport = Qt.size(root.contentRect.width, root.contentRect.height);
        root.setPhase(LiquidContainer.Phase.Open);
        if (emitOpened)
            root.opened();
    }

    function publishMotion(): void {
        const motion = root._motion;
        PanelMotion.outline(motion, root.radius, root.joinRadius, Theme.cornerRadius, root.besideBar);
        const side = root.edge;
        const line = root.contactLine;
        root._frame = LiquidGeometry.edgeFrame(side, motion.start, motion.end, motion.depth, line, root._bleed);
        const back = root._hiddenDepth;
        root.shapeRect = LiquidGeometry.edgeFrame(side, motion.start, motion.end, motion.edgeDepth, line, back);
        const startCorner = root.startHeld ? 0 : motion.corner;
        const endCorner = root.endHeld ? 0 : motion.corner;
        root.radii = LiquidGeometry.freeCorners(side, startCorner, endCorner);
        const sideJoin = root.startHeld || root.endHeld ? motion.wallJoin : 0;
        const join = root.besideBar ? motion.wallJoin : motion.join;
        const touchesBar = root.onBar || root.besideBar;
        const attachment = touchesBar ? LiquidShape.Attachment.Bar : LiquidShape.Attachment.TopEdge + side;
        root.joins = Qt.vector4d(join, sideJoin, motion.pull, attachment);
        root._contentShift = Qt.point(motion.shiftX, motion.shiftY);
        root._contentLevel = motion.content;
    }

    onOnBarChanged: {
        root._motion.pulls = root.onBar;
        root.publishMotion();
    }
    onRadiusChanged: root.publishMotion()
    onJoinRadiusChanged: root.publishMotion()
    onStartHeldChanged: root.publishMotion()
    onEndHeldChanged: root.publishMotion()
    onBesideBarChanged: root.publishMotion()

    FrameAnimation {
        id: motionClock

        property bool first: true

        running: false
        onTriggered: {
            // The first frame after a pause can report time from before the
            // motion began, and a very late one would make the panel leap.
            const seconds = Math.min(frameTime, first ? 0.008 : 0.034);
            first = false;
            PanelMotion.step(root._motion, seconds, root.duration / PanelMotion.nominalDuration, UiMetrics.motionCurve);
            root.publishMotion();
            if (root._motion.done) {
                running = false;
                root.completeMotion();
            }
        }
    }

    onEffectiveOpenChanged: {
        if (effectiveOpen) {
            if (phase === LiquidContainer.Phase.Closed)
                beginPreparing();
            else if (phase === LiquidContainer.Phase.Closing)
                beginOpening();
        } else if (phase !== LiquidContainer.Phase.Closed && phase !== LiquidContainer.Phase.Closing) {
            beginClosing();
        }
    }

    onLingersChanged: {
        if (!lingers && phase === LiquidContainer.Phase.Closing)
            root.moveTo(root.closedRect, false);
    }
    onTargetRectChanged: root.retarget()
    onContactLineChanged: root.retarget()
    on_BleedChanged: {
        if (root.carried)
            root.publishMotion();
    }
    onClosedRectChanged: {
        if (phase === LiquidContainer.Phase.Closed)
            root.rest(false);
        else if (phase === LiquidContainer.Phase.Closing && !lingers)
            root.moveTo(root.closedRect, false);
    }
    onEdgeChanged: {
        root.rest(effectiveOpen && phase !== LiquidContainer.Phase.Preparing);
        if (phase !== LiquidContainer.Phase.Closed && phase !== LiquidContainer.Phase.Preparing)
            root.completeMotion();
    }
    onDurationChanged: {
        if (motionClock.running && root._instant) {
            root.rest(effectiveOpen);
            root.completeMotion();
        }
    }

    function scheduleContentResize(): void {
        if (presented && !contentResizeTimer.running)
            contentResizeTimer.start();
    }

    function scheduleImplicitResize(): void {
        if (followImplicitSize)
            root.scheduleContentResize();
    }

    onContentWidthChanged: root.scheduleContentResize()
    onContentHeightChanged: root.scheduleContentResize()
    onMinimumContentWidthChanged: root.scheduleContentResize()
    onMinimumContentHeightChanged: root.scheduleContentResize()
    onMaximumContentWidthChanged: root.scheduleContentResize()
    onMaximumContentHeightChanged: root.scheduleContentResize()
    onFallbackContentWidthChanged: root.scheduleContentResize()
    onFallbackContentHeightChanged: root.scheduleContentResize()
    onBoundsMarginChanged: root.scheduleContentResize()
    onFollowImplicitSizeChanged: root.scheduleImplicitResize()
    onLiquidSurfaceChanged: {
        if (liquidSurface !== null && presented && autoRaise)
            liquidSurface.activatePresentation(root);
        root.scheduleContentResize();
    }

    Component.onCompleted: {
        root._motion.pulls = root.onBar;
        root.rest(false);
        if (root.effectiveOpen && root.phase === LiquidContainer.Phase.Closed)
            root.beginPreparing();
    }

    Timer {
        id: contentResizeTimer

        // Coalesces the changes of one event loop pass.
        interval: 0
        repeat: false
        onTriggered: root.resolveContentSize()
    }

    Connections {
        target: root.liquidSurface ?? root.parent
        ignoreUnknownSignals: true

        function onWidthChanged(): void {
            root.scheduleContentResize();
        }

        function onHeightChanged(): void {
            root.scheduleContentResize();
        }
    }

    onMeasuredContentSizeChanged: root.scheduleImplicitResize()

    Item {
        id: viewport

        x: root.contentRect.x + root._contentShift.x - root.x
        y: root.contentRect.y + root._contentShift.y - root.y
        width: Math.max(root.contentRect.width, root._viewport.width)
        height: Math.max(root.contentRect.height, root._viewport.height)
        opacity: root._contentLevel
        layer.enabled: root.transitioning && width > 0 && height > 0
        layer.effect: LiquidContentMask {
            frameRect: Qt.rect(-viewport.x, -viewport.y, root.width, root.height)
            radii: root.radii
        }

        Item {
            id: contentItem

            width: root.resolvedContentWidth
            height: root.resolvedContentHeight
        }

        // Swallows pointer input while the presentation moves, and is hidden
        // otherwise. A disabled MouseArea still sets the cursor, which would
        // hide every control's cursor beneath it.
        MouseArea {
            objectName: "liquid-input-shield"
            anchors.fill: parent
            visible: !root.acceptsContentInput
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            preventStealing: true
            onWheel: wheel => wheel.accepted = true
        }
    }
}
