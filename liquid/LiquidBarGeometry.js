.pragma library

function covered(rectangle, shapes) {
    return shapes.some(shape => {
        const overlapsX = rectangle.x < shape.x + shape.width && rectangle.x + rectangle.width > shape.x;
        const overlapsY = rectangle.y < shape.y + shape.height && rectangle.y + rectangle.height > shape.y;
        return overlapsX && overlapsY;
    });
}
