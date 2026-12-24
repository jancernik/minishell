pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.services
import qs.theme
import "LiquidGeometry.js" as LiquidGeometry

// Opens, moves and closes the frame of a liquid presentation, gates its input
// and keeps its content in a stable viewport. Placement components such as
// LiquidDrawer provide the frame and content rects.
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

    enum ContentMotion {
        FixedAtTarget,
        FollowFrame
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

    property rect targetRect: Qt.rect(0, 0, resolvedContentWidth, resolvedContentHeight)
    // The painted frame may bleed past the screen while content stays inside.
    property rect contentRect: targetRect
    property rect closedRect: targetRect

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

    property bool clipContent: true
    property bool clipToTarget: clipContent
    property int contentMotion: LiquidContainer.ContentMotion.FixedAtTarget
    property int duration: Theme.liquidMotionDuration
    // The frame moves on a spring whose response is `duration`, and keeps its
    // speed when retargeted mid-flight. Off, it follows a fixed curve.
    property bool spring: Theme.liquidSpring
    // 0 settles without overshoot. Higher values overshoot and rebound more.
    property real bounce: Theme.liquidBounce
    // Content fades in and grows from `1 - contentScale` a beat after the
    // frame starts opening, and leaves first when it closes.
    property bool contentFade: Theme.liquidContentFade
    property real contentScale: Theme.liquidContentScale
    property int contentOrigin: Item.Center
    // With FollowFrame, the share of the frame's travel the content follows
    // on each axis while opening or closing. Below 1 the content holds nearer
    // its place and the frame grows over it. Resizes always follow fully.
    property real contentTravelX: 1
    property real contentTravelY: 1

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
    // Open, resizing, or opening on a spring that is within a few pixels of
    // its place and only settling its overshoot.
    readonly property bool settled: {
        const Phase = LiquidContainer.Phase;
        return phase === Phase.Open || phase === Phase.Switching || (phase === Phase.Opening && _springNear);
    }
    readonly property rect currentRect: root._visualRect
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
    property rect _visualRect: Qt.rect(0, 0, 0, 0)
    property real _resolvedContentWidth: 0
    property real _resolvedContentHeight: 0
    property int _prepareGeneration: 0
    property int _animationPhase: LiquidContainer.Phase.Closed
    property bool _openingSignalPending: false
    property bool _warnedInvalidSize: false
    property real _lastSwitchTime: 0
    property rect _lastSwitchTarget: Qt.rect(0, 0, 0, 0)
    readonly property bool _followsFrame: contentMotion === LiquidContainer.ContentMotion.FollowFrame
    readonly property bool _contentAnimates: _followsFrame && presented && duration > 0 && !Config.applyingValues
    readonly property bool _emerging: phase !== LiquidContainer.Phase.Open && phase !== LiquidContainer.Phase.Switching
    property real _travelX: contentTravelX
    property real _travelY: contentTravelY
    property real _contentOffsetX: contentRect.x - targetRect.x
    property real _contentOffsetY: contentRect.y - targetRect.y

    signal opened
    signal closed

    x: _visualRect.x
    y: _visualRect.y
    width: Math.max(0, _visualRect.width)
    height: Math.max(0, _visualRect.height)
    shapeRect: Qt.rect(_visualRect.x, _visualRect.y, Math.max(0, _visualRect.width), Math.max(0, _visualRect.height))
    visible: available && presented
    z: 100 + stackOrder

    acceptsInput: presented
    radius: Theme.surfaceRadius
    deformScale: Theme.liquidDeformScale
    maxStretch: Theme.liquidMaxStretch
    stiffness: Theme.liquidStiffness
    damping: Theme.liquidDamping
    bulge: Theme.liquidBulge
    deformContent: Theme.liquidDeformContent
    preserveArea: deformContent
    neck: Theme.liquidNeck

    function show(): void {
        if (root.effectiveOpen && root.liquidSurface !== null)
            root.liquidSurface.activatePresentation(root);
        root.open = true;
    }

    function hide(): void {
        root.open = false;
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
            root.stopMotion();
            root._visualRect = root.closedRect;
            root._reveal = root.contentFade && root.duration > 0 ? 0 : 1;
            Qt.callLater(() => {
                if (root && generation === root._prepareGeneration && root.effectiveOpen)
                    root.beginOpening();
            });
        });
    }

    function beginOpening(): void {
        root._openingSignalPending = true;
        root.setPhase(LiquidContainer.Phase.Opening);
        root.animateTo(root.targetRect, LiquidContainer.Phase.Opening);
        root.revealContent(true);
    }

    function beginClosing(): void {
        ++root._prepareGeneration;
        root.setPhase(LiquidContainer.Phase.Closing);
        root.animateTo(root.closedRect, LiquidContainer.Phase.Closing);
        root.revealContent(false);
    }

    // Opening waits a beat when the content starts hidden. Closing leaves at
    // once and finishes well before the frame.
    function revealContent(show: bool): void {
        revealAnimation.stop();
        const target = show || !root.contentFade ? 1 : 0;
        if (root.duration <= 0 || Config.applyingValues || !root.contentFade) {
            root._reveal = target;
            return;
        }
        revealPause.duration = show && root._reveal === 0 ? root.duration * 0.15 : 0;
        revealFade.to = target;
        revealFade.duration = root.duration * (show ? 0.55 : 0.35);
        revealAnimation.start();
    }

    function beginSwitching(): void {
        if (!root.effectiveOpen)
            return;
        // Content that animates its own size moves the target in small steps
        // every frame. Once the frame is near the target, it follows those
        // steps directly, so it moves with the content.
        const now = Date.now();
        const target = root.targetRect;
        const distance = (a, b) => Math.max(Math.abs(a.width - b.width), Math.abs(a.height - b.height));
        const recent = now - root._lastSwitchTime < 100;
        const smallStep = distance(target, root._lastSwitchTarget) <= 32;
        const near = distance(root._visualRect, root._lastSwitchTarget) <= 32;
        const following = root.followsContentSteps && recent && smallStep && near;
        root._lastSwitchTime = now;
        root._lastSwitchTarget = target;
        root.setPhase(LiquidContainer.Phase.Switching);
        if (following) {
            root.stopMotion();
            root._animationPhase = LiquidContainer.Phase.Switching;
            root._visualRect = target;
            root.completeAnimation();
            return;
        }
        root.animateTo(target, LiquidContainer.Phase.Switching);
    }

    function stopMotion(): void {
        geometryAnimation.stop();
        springMotion.running = false;
        root._springVelocity = Qt.vector4d(0, 0, 0, 0);
        root._springNear = false;
    }

    function animateTo(rectangle: rect, animationPhase: int): void {
        geometryAnimation.stop();
        root._animationPhase = animationPhase;

        if (root.duration <= 0 || Config.applyingValues) {
            root.stopMotion();
            root._visualRect = rectangle;
            root.completeAnimation();
            return;
        }

        // A resize while open keeps time with the content's own layout motion,
        // so content that slides to make room never runs past the frame.
        const resizing = animationPhase === LiquidContainer.Phase.Switching;
        if (root.spring && !resizing) {
            root._springTarget = rectangle;
            springMotion.running = true;
            return;
        }

        springMotion.running = false;
        root._springVelocity = Qt.vector4d(0, 0, 0, 0);

        geometryAnimation.to = rectangle;
        geometryAnimation.duration = resizing ? Math.min(root.duration, UiMetrics.layoutDuration) : root.duration;
        // Opening starts gently and settles a little past the target.
        const opening = animationPhase === LiquidContainer.Phase.Opening;
        geometryAnimation.easing.bezierCurve = opening ? root._openCurve : UiMetrics.motionCurve;
        geometryAnimation.start();
    }

    function completeAnimation(): void {
        if (root._animationPhase === LiquidContainer.Phase.Closing) {
            if (root.effectiveOpen) {
                root.beginPreparing();
                return;
            }
            root._openingSignalPending = false;
            root._visualRect = root.closedRect;
            root.setPhase(LiquidContainer.Phase.Closed);
            root.closed();
            return;
        }

        if (!root.effectiveOpen) {
            root.beginClosing();
            return;
        }

        const emitOpened = root._openingSignalPending;
        root._openingSignalPending = false;
        root._visualRect = root.targetRect;
        root.setPhase(LiquidContainer.Phase.Open);
        if (emitOpened)
            root.opened();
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

    onTargetRectChanged: {
        const Phase = LiquidContainer.Phase;
        if (effectiveOpen && [Phase.Open, Phase.Opening, Phase.Switching].includes(phase))
            beginSwitching();
    }

    onClosedRectChanged: {
        if (phase === LiquidContainer.Phase.Closed)
            _visualRect = closedRect;
        else if (phase === LiquidContainer.Phase.Closing)
            animateTo(closedRect, LiquidContainer.Phase.Closing);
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
        root._visualRect = root.closedRect;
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

    Behavior on _contentOffsetX {
        enabled: root._contentAnimates
        NumberAnimation {
            duration: root.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: UiMetrics.motionCurve
        }
    }

    Behavior on _contentOffsetY {
        enabled: root._contentAnimates
        NumberAnimation {
            duration: root.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: UiMetrics.motionCurve
        }
    }

    property real _reveal: 1
    property rect _springTarget: Qt.rect(0, 0, 0, 0)
    property bool _springNear: false
    // Velocity of x, y, width and height in pixels per second.
    property vector4d _springVelocity: Qt.vector4d(0, 0, 0, 0)

    onContentFadeChanged: {
        revealAnimation.stop();
        root._reveal = 1;
    }

    SequentialAnimation {
        id: revealAnimation

        PauseAnimation {
            id: revealPause
        }
        NumberAnimation {
            id: revealFade

            target: root
            property: "_reveal"
            easing.type: Easing.OutCubic
        }
    }

    // A damped spring per rect component, with response `duration` and a
    // damping ratio of 1 - bounce. Substeps keep it stable on long frames.
    FrameAnimation {
        id: springMotion

        running: false
        onTriggered: {
            const response = Math.max(0.05, root.duration / 1000);
            const omega = 2 * Math.PI / response;
            const stiffness = omega * omega;
            const damping = 2 * Math.max(0.05, 1 - root.bounce) * omega;
            const elapsed = Math.min(Math.max(frameTime, 0), 0.05);
            const steps = Math.max(1, Math.ceil(elapsed / 0.004));
            const step = elapsed / steps;
            const target = root._springTarget;
            const current = root._visualRect;
            const position = [current.x, current.y, current.width, current.height];
            const goal = [target.x, target.y, target.width, target.height];
            const speed = root._springVelocity;
            const velocity = [speed.x, speed.y, speed.z, speed.w];
            let settled = true;
            let near = true;
            for (let i = 0; i < 4; ++i) {
                for (let n = 0; n < steps; ++n) {
                    velocity[i] += (-stiffness * (position[i] - goal[i]) - damping * velocity[i]) * step;
                    position[i] += velocity[i] * step;
                }
                if (Math.abs(position[i] - goal[i]) > 0.5 || Math.abs(velocity[i]) > 20)
                    settled = false;
                if (Math.abs(position[i] - goal[i]) > 6 || Math.abs(velocity[i]) > 150)
                    near = false;
            }
            root._springNear = near;
            if (settled) {
                root.stopMotion();
                root._visualRect = target;
                root.completeAnimation();
                return;
            }
            root._springVelocity = Qt.vector4d(velocity[0], velocity[1], velocity[2], velocity[3]);
            root._visualRect = Qt.rect(position[0], position[1], position[2], position[3]);
        }
    }

    readonly property var _openCurve: [0.32, 0.72, 0.2, 1.12, 1, 1]

    // At rest the content sits at its target whatever the travel share, so
    // the share changes at once, except when a resize interrupts an opening.
    function updateTravel(): void {
        const travelX = root._emerging ? root.contentTravelX : 1;
        const travelY = root._emerging ? root.contentTravelY : 1;
        travelAnimation.stop();
        if (root.phase === LiquidContainer.Phase.Switching && root.duration > 0) {
            travelXAnimation.to = travelX;
            travelYAnimation.to = travelY;
            travelAnimation.start();
            return;
        }
        root._travelX = travelX;
        root._travelY = travelY;
    }

    on_EmergingChanged: root.updateTravel()
    onContentTravelXChanged: root.updateTravel()
    onContentTravelYChanged: root.updateTravel()

    ParallelAnimation {
        id: travelAnimation

        NumberAnimation {
            id: travelXAnimation

            target: root
            property: "_travelX"
            duration: 150
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            id: travelYAnimation

            target: root
            property: "_travelY"
            duration: 150
            easing.type: Easing.OutCubic
        }
    }

    PropertyAnimation {
        id: geometryAnimation

        target: root
        property: "_visualRect"
        easing.type: Easing.BezierSpline
        onFinished: root.completeAnimation()
    }

    Item {
        id: frameClip

        anchors.fill: parent
        clip: root.clipContent
        // While moving, content is cut to the rounded frame, so none shows
        // past its corners.
        layer.enabled: root.clipContent && root.transitioning && width > 0 && height > 0
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: frameMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }

        Item {
            id: targetClip

            readonly property real fixedX: root.contentRect.x - root.x
            readonly property real fixedY: root.contentRect.y - root.y

            x: root._followsFrame ? fixedX + (root._contentOffsetX - fixedX) * root._travelX : fixedX
            y: root._followsFrame ? fixedY + (root._contentOffsetY - fixedY) * root._travelY : fixedY
            width: root.contentRect.width
            height: root.contentRect.height
            clip: root.clipToTarget
            opacity: root._reveal
            scale: 1 - (1 - root._reveal) * root.contentScale
            transformOrigin: root.contentOrigin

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

    Item {
        id: frameMask

        anchors.fill: parent
        visible: false
        layer.enabled: frameClip.layer.enabled

        Rectangle {
            anchors.fill: parent
            topLeftRadius: root.radii.x
            topRightRadius: root.radii.y
            bottomRightRadius: root.radii.z
            bottomLeftRadius: root.radii.w
        }
    }
}
