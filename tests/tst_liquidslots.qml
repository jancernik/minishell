import QtQuick
import QtTest
import "../liquid/LiquidSlots.js" as LiquidSlots

TestCase {
    name: "LiquidSlots"

    function shape(name, filled = true, acceptsInput = true, visible = true) {
        return {
            objectName: name,
            filled,
            acceptsInput,
            visible
        };
    }

    function test_collectFindsShapesInGroups() {
        const bar = shape("bar");
        const drawer = shape("drawer");
        const probe = shape("probe");
        const other = {
            objectName: "timer"
        };
        const group = {
            isLiquidShapeGroup: true,
            children: [drawer, other, probe]
        };
        for (const candidate of [bar, drawer, probe])
            candidate.isLiquidShape = true;

        const found = LiquidSlots.collect([bar, other, group]);
        compare(found.length, 3);
        compare(found[0], bar);
        compare(found[1], drawer);
        compare(found[2], probe);
    }

    function test_overflowNeverTakesInputWithoutPaint() {
        const shapes = [];
        for (let index = 0; index < 9; index++)
            shapes.push(shape("surface-" + index));

        const slots = LiquidSlots.select(shapes, 8, 8);
        compare(slots.painted.length, 8);
        compare(slots.input.length, 8);
        compare(slots.omittedPaint[0], shapes[8]);
        verify(slots.input.indexOf(shapes[8]) < 0);
    }

    function test_transparentInputOnlyShapeDoesNotUseShaderSlot() {
        const shapes = [shape("transparent-bar", false)];
        for (let index = 0; index < 9; index++)
            shapes.push(shape("surface-" + index));

        const slots = LiquidSlots.select(shapes, 8, 8);
        compare(slots.painted.length, 8);
        compare(slots.input.length, 8);
        compare(slots.input[0], shapes[0]);
        compare(slots.omittedInput[0], shapes[8]);
        compare(slots.omittedPaint[0], shapes[9]);
    }

    function test_hiddenShapesReleaseBothSlots() {
        const hidden = shape("hidden", true, true, false);
        const shapes = [hidden, shape("visual-only", true, false), shape("input-only", false, true), shape("interactive", true, true)];
        const slots = LiquidSlots.select(shapes, 2, 2);
        compare(slots.painted.length, 2);
        compare(slots.painted[0], shapes[1]);
        compare(slots.painted[1], shapes[3]);
        compare(slots.input.length, 2);
        compare(slots.input[0], shapes[2]);
        compare(slots.input[1], shapes[3]);
        compare(slots.omittedPaint.length, 0);
        compare(slots.omittedInput.length, 0);
    }
}
