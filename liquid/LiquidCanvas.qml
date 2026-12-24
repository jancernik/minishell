pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// Paints a set of LiquidShapes as one merged signed distance field. Shapes fuse
// where they come within their join radius and separate cleanly again.
//
// `screenRadii` clips the result to the display outline, so a shape reaching a
// corner takes that corner's radius. It draws no chrome of its own.
ShaderEffect {
    id: root

    property var shapes: []
    property color color: UiPalette.surface
    // (topLeft, topRight, bottomRight, bottomLeft) of the display outline.
    property vector4d screenRadii: Qt.vector4d(0, 0, 0, 0)
    // How far the field is grown past that outline, to sit under the masks.
    property real screenBleed: 0

    // Driven by the surface so the shader cap and the input mask agree.
    readonly property int shaderCapacity: 8
    property int maxShapes: shaderCapacity
    readonly property int shapeCount: Math.max(0, Math.min(shapes.length, maxShapes, shaderCapacity))
    readonly property vector2d size: Qt.vector2d(width, height)
    // Size of the screen the shapes' coordinates refer to.
    property vector2d sceneSize: size

    readonly property vector4d zero: Qt.vector4d(0, 0, 0, 0)
    function boxAt(index: int): vector4d {
        return index < shapeCount ? shapes[index].box : zero;
    }

    function radiiAt(index: int): vector4d {
        return index < shapeCount ? shapes[index].radii : zero;
    }

    function joinsAt(index: int): vector4d {
        return index < shapeCount ? shapes[index].joins : zero;
    }

    readonly property vector4d box0: root.boxAt(0)
    readonly property vector4d radii0: root.radiiAt(0)
    readonly property vector4d joins0: root.joinsAt(0)
    readonly property vector4d box1: root.boxAt(1)
    readonly property vector4d radii1: root.radiiAt(1)
    readonly property vector4d joins1: root.joinsAt(1)
    readonly property vector4d box2: root.boxAt(2)
    readonly property vector4d radii2: root.radiiAt(2)
    readonly property vector4d joins2: root.joinsAt(2)
    readonly property vector4d box3: root.boxAt(3)
    readonly property vector4d radii3: root.radiiAt(3)
    readonly property vector4d joins3: root.joinsAt(3)
    readonly property vector4d box4: root.boxAt(4)
    readonly property vector4d radii4: root.radiiAt(4)
    readonly property vector4d joins4: root.joinsAt(4)
    readonly property vector4d box5: root.boxAt(5)
    readonly property vector4d radii5: root.radiiAt(5)
    readonly property vector4d joins5: root.joinsAt(5)
    readonly property vector4d box6: root.boxAt(6)
    readonly property vector4d radii6: root.radiiAt(6)
    readonly property vector4d joins6: root.joinsAt(6)
    readonly property vector4d box7: root.boxAt(7)
    readonly property vector4d radii7: root.radiiAt(7)
    readonly property vector4d joins7: root.joinsAt(7)

    blending: true
    fragmentShader: Qt.resolvedUrl("../shaders/liquid.frag.qsb")
}
