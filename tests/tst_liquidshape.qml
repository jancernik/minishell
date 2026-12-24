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

    function test_joinsReachTheShader() {
        const bar = createTemporaryObject(shapeComponent, scene, {
            attachment: Liquid.LiquidShape.Attachment.IsBar,
            edgeJoinRadius: 15
        });
        const panel = createTemporaryObject(shapeComponent, scene, {
            joinRadius: 40,
            barPull: 3
        });
        canvas.shapes = [bar, panel];
        compareVector(canvas.joins0, Qt.vector4d(32, 15, 0, 1));
        compareVector(canvas.joins1, Qt.vector4d(40, 40, 3, 0));
    }
}
