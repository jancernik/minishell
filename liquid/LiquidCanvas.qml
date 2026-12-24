pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// Paints a set of LiquidShapes as one merged signed distance field. Shapes fuse
// where they come within `smoothing` of each other and separate cleanly again.
//
// `screenRadii` clips the result to the display outline, so a shape reaching a
// corner takes that corner's radius. It draws no chrome of its own.
ShaderEffect {
    id: root

    property var shapes: []
    property color color: UiPalette.surface
    // Radius of every join in the field: surface to surface, surface to bar,
    // surface to screen edge.
    property real smoothing: 32
    // (topLeft, topRight, bottomRight, bottomLeft) of the display outline.
    property vector4d screenRadii: Qt.vector4d(0, 0, 0, 0)
    // How far the field is grown past that outline, to sit under the masks.
    property real screenBleed: 0

    // Driven by the surface so the shader cap and the input mask agree.
    readonly property int shaderCapacity: 8
    property int maxShapes: shaderCapacity
    readonly property int shapeCount: Math.max(0, Math.min(shapes.length, maxShapes, shaderCapacity))
    readonly property vector2d size: Qt.vector2d(width, height)

    readonly property vector4d zero: Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d restWarp: Qt.vector4d(1, 0, 1, 1)
    readonly property vector4d restFlow: Qt.vector4d(0, 0, 1, 0)

    function boxAt(index: int): vector4d {
        return index < shapeCount ? shapes[index].box : zero;
    }

    function radiiAt(index: int): vector4d {
        return index < shapeCount ? shapes[index].radii : zero;
    }

    function warpAt(index: int): vector4d {
        return index < shapeCount ? shapes[index].warp : restWarp;
    }

    function flowAt(index: int): vector4d {
        return index < shapeCount ? shapes[index].flow : restFlow;
    }

    // 0 opts a surface out of joining screen edges in the field.
    function edgeAt(index: int): real {
        return index < shapeCount && shapes[index].joinsScreenEdges ? smoothing : 0;
    }

    readonly property vector4d box0: root.boxAt(0)
    readonly property vector4d radii0: root.radiiAt(0)
    readonly property vector4d warp0: root.warpAt(0)
    readonly property real edge0: root.edgeAt(0)
    readonly property vector4d flow0: root.flowAt(0)
    readonly property vector4d box1: root.boxAt(1)
    readonly property vector4d radii1: root.radiiAt(1)
    readonly property vector4d warp1: root.warpAt(1)
    readonly property real edge1: root.edgeAt(1)
    readonly property vector4d flow1: root.flowAt(1)
    readonly property vector4d box2: root.boxAt(2)
    readonly property vector4d radii2: root.radiiAt(2)
    readonly property vector4d warp2: root.warpAt(2)
    readonly property real edge2: root.edgeAt(2)
    readonly property vector4d flow2: root.flowAt(2)
    readonly property vector4d box3: root.boxAt(3)
    readonly property vector4d radii3: root.radiiAt(3)
    readonly property vector4d warp3: root.warpAt(3)
    readonly property real edge3: root.edgeAt(3)
    readonly property vector4d flow3: root.flowAt(3)
    readonly property vector4d box4: root.boxAt(4)
    readonly property vector4d radii4: root.radiiAt(4)
    readonly property vector4d warp4: root.warpAt(4)
    readonly property real edge4: root.edgeAt(4)
    readonly property vector4d flow4: root.flowAt(4)
    readonly property vector4d box5: root.boxAt(5)
    readonly property vector4d radii5: root.radiiAt(5)
    readonly property vector4d warp5: root.warpAt(5)
    readonly property real edge5: root.edgeAt(5)
    readonly property vector4d flow5: root.flowAt(5)
    readonly property vector4d box6: root.boxAt(6)
    readonly property vector4d radii6: root.radiiAt(6)
    readonly property vector4d warp6: root.warpAt(6)
    readonly property real edge6: root.edgeAt(6)
    readonly property vector4d flow6: root.flowAt(6)
    readonly property vector4d box7: root.boxAt(7)
    readonly property vector4d radii7: root.radiiAt(7)
    readonly property vector4d warp7: root.warpAt(7)
    readonly property real edge7: root.edgeAt(7)
    readonly property vector4d flow7: root.flowAt(7)

    blending: true
    fragmentShader: Qt.resolvedUrl("../shaders/liquid.frag.qsb")
}
