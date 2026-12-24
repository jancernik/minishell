.pragma library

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

function drawerClosed(edge, target, parkDistance, sceneWidth, sceneHeight) {
    const gap = Number.isFinite(parkDistance) ? Math.max(0, parkDistance) : 0;
    if (edge === 3)
        return Qt.rect(-target.width - gap, target.y, target.width, target.height);
    if (edge === 1)
        return Qt.rect(sceneWidth + gap, target.y, target.width, target.height);
    if (edge === 0)
        return Qt.rect(target.x, -target.height - gap, target.width, target.height);
    return Qt.rect(target.x, sceneHeight + gap, target.width, target.height);
}

function budStart(atStart, atEnd, start, length, budLength) {
    if (atStart && !atEnd)
        return start;
    if (atEnd && !atStart)
        return start + length - budLength;
    return start + (length - budLength) / 2;
}

// Narrows a closed drawer across its edge to `share` of its width. Centered
// on `origin`, a position along the edge, when it is finite. Otherwise it
// keeps to a screen edge it touches, or else stays centered.
function drawerBud(edge, closed, share, sceneWidth, sceneHeight, origin) {
    const scale = Number.isFinite(share) ? clamp(share, 0.05, 1) : 1;
    if (scale >= 1)
        return closed;
    const horizontal = edge === 0 || edge === 2;
    if (Number.isFinite(origin)) {
        const start = horizontal ? closed.x : closed.y;
        const length = horizontal ? closed.width : closed.height;
        const budStartAt = clamp(origin, start, start + length) - length * scale / 2;
        if (horizontal)
            return Qt.rect(budStartAt, closed.y, length * scale, closed.height);
        return Qt.rect(closed.x, budStartAt, closed.width, length * scale);
    }
    if (horizontal) {
        const width = closed.width * scale;
        const atStart = closed.x <= 0.5;
        const atEnd = closed.x + closed.width >= sceneWidth - 0.5;
        const x = budStart(atStart, atEnd, closed.x, closed.width, width);
        return Qt.rect(x, closed.y, width, closed.height);
    }
    const height = closed.height * scale;
    const atStart = closed.y <= 0.5;
    const atEnd = closed.y + closed.height >= sceneHeight - 0.5;
    const y = budStart(atStart, atEnd, closed.y, closed.height, height);
    return Qt.rect(closed.x, y, closed.width, height);
}

// Moves a closed drawer that touches one screen edge beside its own further
// into that edge by `share` of its size, so it emerges from the corner.
function drawerCorner(edge, closed, share, sceneWidth, sceneHeight) {
    const amount = Number.isFinite(share) ? clamp(share, 0, 1) : 0;
    if (amount <= 0)
        return closed;
    if (edge === 0 || edge === 2) {
        const atStart = closed.x <= 0.5;
        const atEnd = closed.x + closed.width >= sceneWidth - 0.5;
        const shift = atStart === atEnd ? 0 : (atStart ? -1 : 1) * closed.width * amount;
        return Qt.rect(closed.x + shift, closed.y, closed.width, closed.height);
    }
    const atStart = closed.y <= 0.5;
    const atEnd = closed.y + closed.height >= sceneHeight - 0.5;
    const shift = atStart === atEnd ? 0 : (atStart ? -1 : 1) * closed.height * amount;
    return Qt.rect(closed.x, closed.y + shift, closed.width, closed.height);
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
