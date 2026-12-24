pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// One rounded rectangle in a liquid field. The surface paints the background,
// and anything parented here is ordinary QML content drawn on top.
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

    property real radius: Theme.surfaceRadius
    // (topLeft, topRight, bottomRight, bottomLeft)
    property vector4d radii: Qt.vector4d(radius, radius, radius, radius)

    // Radius of the joins to other shapes and to a screen edge. 0 draws none.
    property real joinRadius: Theme.morphRadius
    property real edgeJoinRadius: joinRadius
    // What the shape is part of, as the shader numbers it. The bar must be the
    // first shape in the field. Its edge follows the panels hanging from it.
    enum Attachment {
        None,
        IsBar,
        Bar,
        TopEdge,
        RightEdge,
        BottomEdge,
        LeftEdge
    }
    property int attachment: LiquidShape.Attachment.None
    // How far this shape moves the bar's edge, in pixels. Positive is down.
    property real barPull: 0

    // The painted rectangle, by default the item's own. A shape animated
    // through one rect binds it here, so the field follows a single change
    // per frame instead of one each for x, y, width and height.
    property rect shapeRect: Qt.rect(x, y, width, height)
    // Where the shape takes pointer input.
    property rect inputRect: shapeRect

    // (centerX, centerY, halfWidth, halfHeight) for the shader.
    readonly property vector4d box: {
        const rect = shapeRect;
        return Qt.vector4d(rect.x + rect.width / 2, rect.y + rect.height / 2, rect.width / 2, rect.height / 2);
    }
    // (join radius, edge join radius, pull on the bar, attachment) for the shader.
    property vector4d joins: Qt.vector4d(joinRadius, edgeJoinRadius, barPull, attachment)
}
