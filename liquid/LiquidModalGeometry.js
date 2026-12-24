.pragma library

function outside(rectangle, x, y) {
    const insideX = x >= rectangle.x && x < rectangle.x + rectangle.width;
    const insideY = y >= rectangle.y && y < rectangle.y + rectangle.height;
    return !insideX || !insideY;
}
