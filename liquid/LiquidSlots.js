.pragma library

// Shapes among `children`, including those inside a LiquidShapeGroup, in
// declaration order.
function collect(children) {
    const found = [];
    for (const child of children) {
        if (child.isLiquidShape === true)
            found.push(child);
        else if (child.isLiquidShapeGroup === true)
            found.push(...collect(child.children));
    }
    return found;
}

function select(shapes, paintCapacity, inputCapacity) {
    const painted = [];
    const input = [];
    const omittedPaint = [];
    const omittedInput = [];

    for (const shape of shapes) {
        if (!shape.visible)
            continue;

        if (shape.filled) {
            if (painted.length < paintCapacity)
                painted.push(shape);
            else {
                omittedPaint.push(shape);
                continue;
            }
        }

        if (shape.acceptsInput) {
            if (input.length < inputCapacity)
                input.push(shape);
            else
                omittedInput.push(shape);
        }
    }

    return {
        painted,
        input,
        omittedPaint,
        omittedInput
    };
}
