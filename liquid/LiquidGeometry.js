.pragma library

// `length` rounded to whole display pixels at `scale` pixels per unit.
function wholePixels(length, scale) {
    return scale > 0 ? Math.round(length * scale) / scale : length;
}

function clamp(value, minimum, maximum) {
    return Math.max(minimum, Math.min(maximum, value));
}

function positiveOr(value, fallback) {
    return Number.isFinite(value) && value > 0 ? value : fallback;
}

function boundedDimension(requested, minimum, maximum, scene, inset) {
    const sceneLimit = Number.isFinite(scene) ? Math.max(0, scene) : 0;
    const available = Math.min(sceneLimit, Math.max(1, sceneLimit - inset * 2));
    const upper = Math.min(available, positiveOr(maximum, available));
    const lower = Math.min(upper, positiveOr(minimum, 1));
    return clamp(Number.isFinite(requested) ? requested : lower, lower, upper);
}

// Clamps the requested size between the minimum and maximum sizes and to the
// scene less `margin` on every side. Sizes are Qt.size values. Non-finite or
// non-positive limits are ignored.
function boundedSize(requested, minimum, maximum, scene, margin) {
    const inset = Number.isFinite(margin) ? Math.max(0, margin) : 0;
    const width = boundedDimension(requested.width, minimum.width, maximum.width, scene.width, inset);
    const height = boundedDimension(requested.height, minimum.height, maximum.height, scene.height, inset);
    return Qt.size(width, height);
}

// Places content of `size` along `edge` of a `scene` sized area. Both are
// Qt.size values.
function drawerTarget(edge, alignment, inset, offset, size, scene) {
    const sceneW = Number.isFinite(scene.width) ? Math.max(0, scene.width) : 0;
    const sceneH = Number.isFinite(scene.height) ? Math.max(0, scene.height) : 0;
    const contentW = clamp(Number.isFinite(size.width) ? size.width : 0, 0, sceneW);
    const contentH = clamp(Number.isFinite(size.height) ? size.height : 0, 0, sceneH);
    const gap = Number.isFinite(inset) ? inset : 0;
    const shift = Number.isFinite(offset) ? offset : 0;
    let x = shift;
    let y = shift;

    if (edge === 3)
        x = gap;
    else if (edge === 1)
        x = sceneW - contentW - gap;
    else if (alignment & Qt.AlignRight)
        x = sceneW - contentW - shift;
    else if (alignment & Qt.AlignHCenter)
        x = (sceneW - contentW) / 2 + shift;

    if (edge === 0)
        y = gap;
    else if (edge === 2)
        y = sceneH - contentH - gap;
    else if (alignment & Qt.AlignBottom)
        y = sceneH - contentH - shift;
    else if (alignment & Qt.AlignVCenter)
        y = (sceneH - contentH) / 2 + shift;

    return Qt.rect(clamp(x, 0, sceneW - contentW), clamp(y, 0, sceneH - contentH), contentW, contentH);
}

// Whether two rectangles share any area.
function overlap(first, second) {
    const alongX = first.x < second.x + second.width && first.x + first.width > second.x;
    return alongX && first.y < second.y + second.height && first.y + first.height > second.y;
}

function drawerFrame(contentRect, cornerBleed, sceneWidth, sceneHeight) {
    const bleed = Number.isFinite(cornerBleed) ? Math.max(0, cornerBleed) : 0;
    const extendLeft = contentRect.x <= 0.5;
    const extendTop = contentRect.y <= 0.5;
    const extendRight = contentRect.x + contentRect.width >= sceneWidth - 0.5;
    const extendBottom = contentRect.y + contentRect.height >= sceneHeight - 0.5;

    const left = extendLeft ? bleed : 0;
    const top = extendTop ? bleed : 0;
    const right = extendRight ? bleed : 0;
    const bottom = extendBottom ? bleed : 0;

    const width = contentRect.width + left + right;
    const height = contentRect.height + top + bottom;
    return Qt.rect(contentRect.x - left, contentRect.y - top, width, height);
}

function runsAlongX(edge) {
    return edge === 0 || edge === 2;
}

// The rectangle spanning `start` to `end` along `edge`, reaching `depth` away
// from the attached line at `contact` and `back` behind it.
function edgeFrame(edge, start, end, depth, contact, back) {
    const length = Math.max(0, end - start);
    const thickness = Math.max(0, depth + back);
    if (edge === 0)
        return Qt.rect(start, contact - back, length, thickness);
    if (edge === 2)
        return Qt.rect(start, contact - depth, length, thickness);
    if (edge === 3)
        return Qt.rect(contact - back, start, thickness, length);
    return Qt.rect(contact - depth, start, thickness, length);
}

// How far `rect` reaches from the attached line at `contact`.
function depthFrom(edge, rect, contact) {
    if (edge === 0)
        return rect.y + rect.height - contact;
    if (edge === 2)
        return contact - rect.y;
    return edge === 3 ? rect.x + rect.width - contact : contact - rect.x;
}

// (topLeft, topRight, bottomRight, bottomLeft) with `start` and `end` on the
// two corners away from `edge`, and square corners on it.
function freeCorners(edge, start, end) {
    if (edge === 0)
        return Qt.vector4d(0, 0, end, start);
    if (edge === 2)
        return Qt.vector4d(start, end, 0, 0);
    return edge === 3 ? Qt.vector4d(0, start, end, 0) : Qt.vector4d(start, 0, 0, end);
}

// Where a drawer with this `target` frame starts and ends its motion: flat on
// its attached line, `length` wide around `origin`. A side held by a screen
// edge or the bar stays where it is. Without a finite origin the drawer comes
// out of its held side, or else out of its middle.
function drawerClosed(edge, target, contact, origin, length, startHeld, endHeld) {
    const alongX = runsAlongX(edge);
    const first = alongX ? target.x : target.y;
    const last = first + (alongX ? target.width : target.height);
    const span = clamp(length, 0, last - first);
    let middle = (first + last) / 2;
    if (Number.isFinite(origin))
        middle = clamp(origin, first, last);
    else if (startHeld !== endHeld)
        middle = startHeld ? first + span / 2 : last - span / 2;
    const start = startHeld ? first : middle - span / 2;
    const end = endHeld ? last : middle + span / 2;
    return edgeFrame(edge, start, Math.max(start, end), 0, contact, 0);
}

// Top-left point for an item of `size` at a named position on a `scene` sized
// screen, below `topInset` and `margin` from the edges. Sizes are Qt.size values.
function screenPosition(position, size, scene, topInset, margin) {
    const verticalCenter = position === "left-center" || position === "center" || position === "right-center";
    let x = margin;
    let y = topInset + margin;

    if (position.indexOf("right") >= 0)
        x = scene.width - size.width - margin;
    else if (position.indexOf("center") >= 0 && position !== "left-center")
        x = (scene.width - size.width) / 2;

    if (position.indexOf("bottom") >= 0)
        y = scene.height - size.height - margin;
    else if (verticalCenter)
        y = (scene.height - size.height) / 2;

    return Qt.point(x, y);
}
