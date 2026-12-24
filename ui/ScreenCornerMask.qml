pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// One rounded display corner, filled outside its arc.
Item {
    id: root

    required property int corner
    property real radius: Math.min(width, height)
    property color color: "black"
    // Pushes the straight sides out past the vertex and leaves the arc in place,
    // so the mask can tuck under whatever it abuts. Two antialiased edges that
    // meet exactly leave a faint seam, and an overlap puts the join inside
    // opaque material.
    property real overlap: 0

    enum Corner {
        TopLeft,
        TopRight,
        BottomRight,
        BottomLeft
    }

    readonly property var outline: {
        const clampedRadius = Math.max(0, Math.min(root.radius, width, height));
        let centerX;
        let centerY;
        let vertexX;
        let vertexY;
        let startAngle;
        let endAngle;

        if (corner === ScreenCornerMask.TopLeft) {
            centerX = clampedRadius;
            centerY = clampedRadius;
            vertexX = 0;
            vertexY = 0;
            startAngle = Math.PI;
            endAngle = 1.5 * Math.PI;
        } else if (corner === ScreenCornerMask.TopRight) {
            centerX = width - clampedRadius;
            centerY = clampedRadius;
            vertexX = width;
            vertexY = 0;
            startAngle = 1.5 * Math.PI;
            endAngle = 2 * Math.PI;
        } else if (corner === ScreenCornerMask.BottomRight) {
            centerX = width - clampedRadius;
            centerY = height - clampedRadius;
            vertexX = width;
            vertexY = height;
            startAngle = 0;
            endAngle = 0.5 * Math.PI;
        } else {
            centerX = clampedRadius;
            centerY = height - clampedRadius;
            vertexX = 0;
            vertexY = height;
            startAngle = 0.5 * Math.PI;
            endAngle = Math.PI;
        }

        const arc = [];
        const steps = Math.max(24, Math.ceil(clampedRadius * 4));

        for (let index = 0; index <= steps; index++) {
            const progress = index / steps;
            const angle = startAngle + (endAngle - startAngle) * progress;
            arc.push(Qt.point(centerX + clampedRadius * Math.cos(angle), centerY + clampedRadius * Math.sin(angle)));
        }

        // Each end of the arc sits on one of the two straight sides, and is
        // extended along that side, away from the arc's center.
        const spreadX = Math.sign(vertexX - centerX) * root.overlap;
        const spreadY = Math.sign(vertexY - centerY) * root.overlap;
        const first = arc[0];
        const last = arc[arc.length - 1];

        // Arc ends on a mostly horizontal tangent spread sideways, others vertically.
        const spread = (point, angle) => {
            const sideways = Math.abs(Math.cos(angle)) > 0.5;
            return sideways ? Qt.point(point.x + spreadX, point.y) : Qt.point(point.x, point.y + spreadY);
        };
        const points = [Qt.point(vertexX + spreadX, vertexY + spreadY)];
        points.push(spread(first, startAngle));
        for (const point of arc)
            points.push(point);
        points.push(spread(last, endAngle));

        return points;
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.color
            strokeColor: "transparent"
            strokeWidth: 0

            PathPolyline {
                path: root.outline
            }
        }
    }
}
