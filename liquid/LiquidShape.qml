pragma ComponentBehavior: Bound

import QtQuick

// One rounded rectangle in a liquid field. The surface paints the background.
// Anything parented here is ordinary QML content drawn on top and carried by
// the same deformation.
//
// A LiquidSurface finds the shapes declared in it, paints them and adds them to
// its input region. Shapes are children of the surface, directly or through a
// LiquidShapeGroup, so their coordinates are the ones the field is evaluated in.
Item {
    id: root

    // A shape can host content without joining the field, which is how the bar
    // keeps its content while its background is switched off.
    property bool filled: true
    property bool acceptsInput: false

    readonly property bool isLiquidShape: true

    // A surface whose corners against a screen edge are drawn as geometry
    // beneath the field sets this false, so the field leaves those corners
    // alone and does not shape them a second time.
    property bool joinsScreenEdges: true

    property real radius: 24
    property real topLeftRadius: -1
    property real topRightRadius: -1
    property real bottomRightRadius: -1
    property real bottomLeftRadius: -1

    // Carrying the deformation into the content also deforms its input areas,
    // so a shape that is dragged by its own handle leaves this off.
    property bool deformContent: true
    // Stretching along the travel compresses across it, keeping the area.
    // Without it the outline only grows outward, so rigid content stays
    // inside it.
    property bool preserveArea: true

    property real stiffness: 200
    property real damping: 16
    // Stretch per pixel/second of travel. 0 keeps the shape rigid.
    property real deformScale: 0.0005
    property real maxStretch: 0.35
    // Below this speed the shape is treated as stationary.
    readonly property real motionThreshold: 5
    // While moving at `flowSpeed`, the faces across the travel bow out by
    // `bulge` pixels and the shape's joins widen by `neck` times their radius.
    // Both ease in and out through the same spring as the deformation.
    property real bulge: 0
    property real neck: 0
    readonly property real flowSpeed: 2500

    // Symmetric deformation matrix (m00, m01, m11), identity at rest. It is
    // written once per frame, and bindings read it instead of the m00 to m11
    // views, so each binding updates once per frame.
    property vector3d deformation: Qt.vector3d(1, 0, 1)
    readonly property real m00: deformation.x
    readonly property real m01: deformation.y
    readonly property real m11: deformation.z
    property real velocity00: 0
    property real velocity01: 0
    property real velocity11: 0
    // Spring state of the flow, a travel direction scaled 0..1 by speed.
    property vector2d flowLevel: Qt.vector2d(0, 0)
    property vector2d flowVelocity: Qt.vector2d(0, 0)
    property real previousX: 0
    property real previousY: 0
    property bool tracking: false

    // The painted rectangle, by default the item's own. A shape animated
    // through one rect binds it here, so the field follows a single change
    // per frame instead of one each for x, y, width and height.
    property rect shapeRect: Qt.rect(x, y, width, height)
    readonly property real centerX: shapeRect.x + shapeRect.width / 2
    readonly property real centerY: shapeRect.y + shapeRect.height / 2

    function atRest(): bool {
        const offset = Math.abs(m00 - 1) + Math.abs(m01) + Math.abs(m11 - 1);
        const speed = Math.abs(velocity00) + Math.abs(velocity01) + Math.abs(velocity11);
        const flowing = Math.abs(flowLevel.x) + Math.abs(flowLevel.y) > 0.01;
        const flowChange = Math.abs(flowVelocity.x) + Math.abs(flowVelocity.y);
        return offset < 0.0005 && speed < 0.005 && !flowing && flowChange < 0.01;
    }

    // (bulge vector in pixels, join radius scale, unused) for the shader.
    readonly property vector4d flow: {
        const level = flowLevel;
        const amount = Math.min(1, Math.sqrt(level.x * level.x + level.y * level.y));
        return Qt.vector4d(level.x * bulge, level.y * bulge, 1 + neck * amount, 0);
    }

    readonly property vector4d box: {
        const rect = shapeRect;
        return Qt.vector4d(rect.x + rect.width / 2, rect.y + rect.height / 2, rect.width / 2, rect.height / 2);
    }

    function resolvedRadius(override: real): real {
        return override < 0 ? radius : override;
    }

    // Screen contact is handled continuously by the field. Changing these
    // radii at the exact contact point would introduce a visible discontinuity.
    readonly property vector4d radii: {
        const topLeft = resolvedRadius(topLeftRadius);
        const topRight = resolvedRadius(topRightRadius);
        return Qt.vector4d(topLeft, topRight, resolvedRadius(bottomRightRadius), resolvedRadius(bottomLeftRadius));
    }

    // (inverse m00, inverse m01, inverse m11, gradient correction) for the shader.
    readonly property vector4d warp: {
        const m00 = deformation.x;
        const m01 = deformation.y;
        const m11 = deformation.z;
        const determinant = m00 * m11 - m01 * m01;
        if (Math.abs(determinant) < 1e-6)
            return Qt.vector4d(1, 0, 1, 1);

        // Evaluating the undeformed field at the inverse-transformed point
        // scales distances by the matrix eigenvalues. The smaller one is the
        // safe Lipschitz bound, so the field never overshoots a real distance.
        const mean = (m00 + m11) / 2;
        const spread = Math.sqrt(Math.pow((m00 - m11) / 2, 2) + m01 * m01);
        return Qt.vector4d(m11 / determinant, -m01 / determinant, m00 / determinant, Math.max(mean - spread, 0.01));
    }

    // Applies the deformation about the shape's center, for content transforms.
    readonly property matrix4x4 deformMatrix: {
        const m00 = deformation.x;
        const m01 = deformation.y;
        const m11 = deformation.z;
        const halfWidth = width / 2;
        const halfHeight = height / 2;
        const translateX = halfWidth - (m00 * halfWidth + m01 * halfHeight);
        const translateY = halfHeight - (m01 * halfWidth + m11 * halfHeight);
        return Qt.matrix4x4(m00, m01, 0, translateX, m01, m11, 0, translateY, 0, 0, 1, 0, 0, 0, 0, 1);
    }

    transform: Matrix4x4 {
        matrix: root.deformContent ? root.deformMatrix : Qt.matrix4x4()
    }

    onShapeRectChanged: root.wake()

    function wake(): void {
        if ((deformScale > 0 || bulge > 0 || neck > 0) && !spring.running)
            spring.running = true;
    }

    function settle(): void {
        spring.running = false;
        tracking = false;
        deformation = Qt.vector3d(1, 0, 1);
        velocity00 = 0;
        velocity01 = 0;
        velocity11 = 0;
        flowLevel = Qt.vector2d(0, 0);
        flowVelocity = Qt.vector2d(0, 0);
    }

    FrameAnimation {
        id: spring

        running: false

        onTriggered: {
            // A long gap means the surface was not rendering, not that the
            // shape moved. Its velocity would snap the shape to full stretch,
            // so the frame re-anchors and is skipped, like a zero-length frame.
            // Settling is still checked, so skipped frames cannot leave the
            // spring running.
            if (frameTime > 0.1 || frameTime < 0.0005) {
                root.previousX = root.centerX;
                root.previousY = root.centerY;
                if (root.tracking && root.atRest())
                    root.settle();
                return;
            }

            const step = frameTime;

            if (!root.tracking) {
                root.previousX = root.centerX;
                root.previousY = root.centerY;
                root.tracking = true;
                return;
            }

            const velocityX = (root.centerX - root.previousX) / step;
            const velocityY = (root.centerY - root.previousY) / step;
            root.previousX = root.centerX;
            root.previousY = root.centerY;

            const speed = Math.sqrt(velocityX * velocityX + velocityY * velocityY);

            let target00 = 1;
            let target01 = 0;
            let target11 = 1;
            let flowX = 0;
            let flowY = 0;

            if (speed > root.motionThreshold) {
                const flowScale = Math.min(1, speed / root.flowSpeed) / speed;
                flowX = velocityX * flowScale;
                flowY = velocityY * flowScale;
                const stretch = 1 + Math.min(speed * root.deformScale, root.maxStretch);
                const compress = root.preserveArea ? 1 / stretch : 1;
                const cosine = velocityX / speed;
                const sine = velocityY / speed;
                target00 = stretch * cosine * cosine + compress * sine * sine;
                target01 = (stretch - compress) * cosine * sine;
                target11 = stretch * sine * sine + compress * cosine * cosine;
            }

            // Damping is resolved against the new velocity, so the friction
            // factor stays inside (0, 1) for any frame length and a long frame
            // cannot pump the spring.
            const friction = 1 / (1 + root.damping * step);

            root.velocity00 = (root.velocity00 - root.stiffness * (root.m00 - target00) * step) * friction;
            root.velocity01 = (root.velocity01 - root.stiffness * (root.m01 - target01) * step) * friction;
            root.velocity11 = (root.velocity11 - root.stiffness * (root.m11 - target11) * step) * friction;

            const next00 = root.m00 + root.velocity00 * step;
            const next01 = root.m01 + root.velocity01 * step;
            const next11 = root.m11 + root.velocity11 * step;
            root.deformation = Qt.vector3d(next00, next01, next11);

            const flowVelocityX = (root.flowVelocity.x - root.stiffness * (root.flowLevel.x - flowX) * step) * friction;
            const flowVelocityY = (root.flowVelocity.y - root.stiffness * (root.flowLevel.y - flowY) * step) * friction;
            root.flowVelocity = Qt.vector2d(flowVelocityX, flowVelocityY);
            const level = root.flowLevel;
            root.flowLevel = Qt.vector2d(level.x + flowVelocityX * step, level.y + flowVelocityY * step);

            if (speed < root.motionThreshold && root.atRest())
                root.settle();
        }
    }
}
