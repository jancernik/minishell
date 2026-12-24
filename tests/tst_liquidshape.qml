import QtQuick
import QtTest
import "../liquid" as Liquid

TestCase {
    id: testCase

    name: "LiquidShape"
    when: windowShown

    Item {
        id: scene
        width: 800
        height: 600

        Liquid.LiquidCanvas {
            id: canvas
            width: 800
            height: 600
            visible: false
        }
    }

    Component {
        id: shapeComponent

        Liquid.LiquidShape {
            x: 100
            y: 100
            width: 120
            height: 80
            radius: 24
            deformScale: 0
        }
    }

    function expectNear(actual, expected, message) {
        verify(Math.abs(actual - expected) < 0.001, (message || "value") + ": expected " + expected + ", got " + actual);
    }

    function compareVector(actual, expected) {
        expectNear(actual.x, expected.x, "x");
        expectNear(actual.y, expected.y, "y");
        expectNear(actual.z, expected.z, "z");
        expectNear(actual.w, expected.w, "w");
    }

    function init() {
        canvas.shapes = [];
        canvas.maxShapes = 8;
    }

    function test_freeShapeKeepsAllCornerRadii() {
        const shape = createTemporaryObject(shapeComponent, scene);
        compareVector(shape.radii, Qt.vector4d(24, 24, 24, 24));
    }

    function test_screenContactKeepsCornerRadiiContinuous() {
        const shape = createTemporaryObject(shapeComponent, scene, {
            x: 1,
            y: 519
        });
        compareVector(shape.radii, Qt.vector4d(24, 24, 24, 24));

        shape.x = 0;
        shape.y = 520;
        compareVector(shape.radii, Qt.vector4d(24, 24, 24, 24));

        shape.x = -24;
        shape.y = 544;
        compareVector(shape.radii, Qt.vector4d(24, 24, 24, 24));
    }

    function test_explicitCornerOverridesRemainStableAtScreenEdges() {
        const shape = createTemporaryObject(shapeComponent, scene, {
            x: 100,
            topLeftRadius: 7,
            bottomRightRadius: 11
        });
        compareVector(shape.radii, Qt.vector4d(7, 24, 11, 24));
        shape.x = 0;
        compareVector(shape.radii, Qt.vector4d(7, 24, 11, 24));
    }

    function test_warpIsIdentityAtRest() {
        const shape = createTemporaryObject(shapeComponent, scene);
        compareVector(shape.warp, Qt.vector4d(1, 0, 1, 1));
    }

    function test_warpUsesInverseAndSafeGradientScale() {
        const shape = createTemporaryObject(shapeComponent, scene, {
            deformation: Qt.vector3d(2, 0, 0.5)
        });
        compareVector(shape.warp, Qt.vector4d(0.5, 0, 2, 0.5));

        shape.deformation = Qt.vector3d(0, 0, 0);
        compareVector(shape.warp, Qt.vector4d(1, 0, 1, 1));
    }

    function test_settleResetsDeformationState() {
        const shape = createTemporaryObject(shapeComponent, scene, {
            deformation: Qt.vector3d(1.2, 0.1, 0.8),
            velocity00: 3,
            velocity01: 2,
            velocity11: 1,
            tracking: true
        });
        shape.settle();
        compare(shape.m00, 1);
        compare(shape.m01, 0);
        compare(shape.m11, 1);
        compare(shape.velocity00, 0);
        compare(shape.velocity01, 0);
        compare(shape.velocity11, 0);
        verify(!shape.tracking);
    }

    function test_canvasNeverExceedsEightShaderSlots() {
        const shapes = [];
        for (let index = 0; index < 10; ++index) {
            shapes.push(createTemporaryObject(shapeComponent, scene, {
                objectName: "shape-" + index,
                x: 10 + index * 20
            }));
        }

        canvas.shapes = shapes;
        canvas.maxShapes = 20;
        compare(canvas.shaderCapacity, 8);
        compare(canvas.shapeCount, 8);
        compare(canvas.boxAt(7), shapes[7].box);
        compareVector(canvas.boxAt(8), Qt.vector4d(0, 0, 0, 0));

        canvas.maxShapes = 3;
        compare(canvas.shapeCount, 3);
        compareVector(canvas.boxAt(3), Qt.vector4d(0, 0, 0, 0));

        canvas.maxShapes = -1;
        compare(canvas.shapeCount, 0);
    }

    function test_shapeCanOptOutOfScreenEdgeJoins() {
        const joined = createTemporaryObject(shapeComponent, scene, {
            joinsScreenEdges: true
        });
        const isolated = createTemporaryObject(shapeComponent, scene, {
            joinsScreenEdges: false
        });
        canvas.shapes = [joined, isolated];
        canvas.smoothing = 32;
        compare(canvas.edgeAt(0), 32);
        compare(canvas.edgeAt(1), 0);
    }
}
