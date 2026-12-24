pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// One rounded display corner, filled outside its arc.
Item {
    id: root

    required property int corner
    property real radius: Math.min(width, height)
    property color color: "black"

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

        const points = [Qt.point(vertexX, vertexY)];
        const steps = Math.max(24, Math.ceil(clampedRadius * 4));

        for (let index = 0; index <= steps; index++) {
            const progress = index / steps;
            const angle = startAngle + (endAngle - startAngle) * progress;
            points.push(Qt.point(centerX + clampedRadius * Math.cos(angle), centerY + clampedRadius * Math.sin(angle)));
        }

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
