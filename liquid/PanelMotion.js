.pragma library

// How a panel grows out of the edge it is attached to and returns to it.
// Positions are measured from that edge: `start` and `end` run along it and
// `travel` runs away from it, so one motion serves every edge.
//
// A state is one object changed in place, because objects created on every
// frame slow the frames after them. Every value that shapes the outline is a
// smooth function of the visible depth, so opening, closing and reversing pass
// through the same shapes.

// The duration setting, in milliseconds, at which the springs run at the pace
// written here. Other values stretch them in time.
const nominalDuration = 450;
// The travel of a closed panel, far enough behind the edge to show nothing.
const parked = -9;
// Seconds between spring steps, short enough to stay stable on long frames.
const longestStep = 0.0025;
// How far the bar's edge follows a fast panel, in pixels, and the speed at
// which it is most of the way there.
const pullLimit = 3;
const pullSpeed = 1800;

function create() {
    return {
        start: 0,
        end: 0,
        travel: parked,
        startVelocity: 0,
        endVelocity: 0,
        travelVelocity: 0,
        startGoal: 0,
        endGoal: 0,
        travelGoal: parked,
        toStart: 0,
        toEnd: 0,
        toTravel: parked,
        // Extent of the open panel.
        fullLength: 1,
        fullDepth: 1,
        // The depth at which the outline counts as complete.
        reference: 1,
        open: false,
        springing: false,
        resizing: false,
        resizeTime: 0,
        resizeDuration: 1,
        fromStart: 0,
        fromEnd: 0,
        fromTravel: 0,
        fromShiftX: 0,
        fromShiftY: 0,
        // Offset of the content from its final place.
        shiftX: 0,
        shiftY: 0,
        contentGoal: 0,
        content: 0,
        pulls: false,
        pull: 0,
        pullVelocity: 0,
        near: false,
        done: true,
        depth: 0,
        edgeDepth: 0,
        corner: 0,
        join: 0,
        wallJoin: 0
    };
}

function clamp01(value) {
    return Math.max(0, Math.min(1, value));
}

function ease(value) {
    const t = clamp01(value);
    return t * t * t * (t * (6 * t - 15) + 10);
}

function toward(value, goal, time, step) {
    return value + (goal - value) * (1 - Math.exp(-step / time));
}

function springVelocity(position, velocity, goal, response, damping, step) {
    const omega = 2 * Math.PI / response;
    return velocity + (-omega * omega * (position - goal) - 2 * damping * omega * velocity) * step;
}

// Puts the panel at rest, open at `depth` or closed.
function place(m, start, end, depth, open) {
    m.start = m.startGoal = m.toStart = start;
    m.end = m.endGoal = m.toEnd = end;
    m.travel = m.travelGoal = m.toTravel = open ? depth : parked;
    m.startVelocity = m.endVelocity = m.travelVelocity = 0;
    m.shiftX = m.shiftY = 0;
    m.content = m.contentGoal = open ? 1 : 0;
    m.pull = m.pullVelocity = 0;
    m.open = open;
    m.springing = m.resizing = false;
    m.near = open;
    m.done = true;
    if (open)
        setFull(m, start, end, depth);
    m.reference = m.fullDepth;
}

function setFull(m, start, end, depth) {
    m.fullLength = Math.max(1, end - start);
    m.fullDepth = Math.max(1, depth);
}

// Sends the panel to an open size, or back to its trigger, on springs. A panel
// that is already moving keeps its speed.
function aim(m, start, end, depth, open) {
    if (!m.springing) {
        m.startGoal = m.start;
        m.endGoal = m.end;
        m.travelGoal = m.travel;
    }
    m.springing = true;
    m.resizing = false;
    m.open = open;
    m.near = false;
    m.done = false;
    m.toStart = start;
    m.toEnd = end;
    m.toTravel = open ? depth : parked;
    if (open)
        setFull(m, start, end, depth);
}

// Takes an open panel to another size along a fixed curve, in step with the
// content that changes with it.
function resize(m, start, end, depth, seconds) {
    m.springing = false;
    m.resizing = true;
    m.resizeTime = 0;
    m.resizeDuration = Math.max(0.001, seconds);
    m.fromStart = m.start;
    m.fromEnd = m.end;
    m.fromTravel = m.travel;
    m.fromShiftX = m.shiftX;
    m.fromShiftY = m.shiftY;
    m.toStart = start;
    m.toEnd = end;
    m.toTravel = depth;
    m.open = true;
    m.near = true;
    m.done = false;
    setFull(m, start, end, depth);
}

// Progress of a cubic Bezier easing curve [x1, y1, x2, y2, ...] at time `t`.
function curveAt(curve, t) {
    if (t <= 0 || t >= 1)
        return clamp01(t);
    let low = 0;
    let high = 1;
    let u = t;
    for (let i = 0; i < 20; ++i) {
        const v = 1 - u;
        if (3 * v * v * u * curve[0] + 3 * v * u * u * curve[2] + u * u * u < t)
            low = u;
        else
            high = u;
        u = (low + high) / 2;
    }
    const v = 1 - u;
    return 3 * v * v * u * curve[1] + 3 * v * u * u * curve[3] + u * u * u;
}

// Advances by `seconds`. `scale` stretches the springs in time and leaves
// resizes alone, and `curve` is the resize easing.
function step(m, seconds, scale, curve) {
    if (m.done || seconds <= 0)
        return;
    // The duration can become zero while a panel moves.
    if (scale <= 0) {
        place(m, m.toStart, m.toEnd, m.toTravel, m.open);
        return;
    }
    if (m.resizing)
        advanceResize(m, seconds, scale, curve);
    const elapsed = seconds / scale;
    const count = Math.max(1, Math.ceil(elapsed / longestStep));
    for (let i = 0; i < count && !m.done; ++i)
        advance(m, elapsed / count);
}

function advanceResize(m, seconds, scale, curve) {
    m.resizeTime += seconds;
    const progress = curveAt(curve, m.resizeTime / m.resizeDuration);
    const start = m.fromStart + (m.toStart - m.fromStart) * progress;
    const end = m.fromEnd + (m.toEnd - m.fromEnd) * progress;
    const travel = m.fromTravel + (m.toTravel - m.fromTravel) * progress;
    // The springs take over at this speed if the panel closes midway.
    m.startVelocity = (start - m.start) * scale / seconds;
    m.endVelocity = (end - m.end) * scale / seconds;
    m.travelVelocity = (travel - m.travel) * scale / seconds;
    m.start = start;
    m.end = end;
    m.travel = travel;
    m.shiftX = m.fromShiftX * (1 - progress);
    m.shiftY = m.fromShiftY * (1 - progress);
}

function advance(m, step) {
    if (m.springing)
        advanceSprings(m, step);

    // The bar's edge has a slower spring than the panel, so it is still moving
    // when a closing panel is gone, and settles after it.
    const pullGoal = m.pulls && m.springing ? pullLimit * Math.tanh(m.travelVelocity / pullSpeed) : 0;
    m.pullVelocity = springVelocity(m.pull, m.pullVelocity, pullGoal, 0.4, 0.8, step);
    m.pull += m.pullVelocity * step;

    // Content waits for room and not for time, so it stays right at any size
    // and speed, and a reversed panel continues from the opacity it has.
    let room = m.open ? 1 : 0;
    if (m.open && m.springing)
        room = ease(((m.end - m.start) / m.fullLength - 0.6) / 0.35);
    const contentTime = m.open ? 0.04 : 0.028;
    m.contentGoal = toward(m.contentGoal, room, contentTime, step);
    m.content = toward(m.content, m.contentGoal, contentTime, step);

    finishWhenStill(m);
}

// Each spring follows a goal that itself eases to the target, so it starts and
// stops without a jump in speed.
function advanceSprings(m, step) {
    m.startGoal = toward(m.startGoal, m.toStart, 0.03, step);
    m.endGoal = toward(m.endGoal, m.toEnd, 0.03, step);
    m.travelGoal = toward(m.travelGoal, m.toTravel, m.open ? 0.04 : 0.03, step);
    const sides = m.open ? 0.34 : 0.4;
    m.startVelocity = springVelocity(m.start, m.startVelocity, m.startGoal, sides, 1, step);
    m.start += m.startVelocity * step;
    m.endVelocity = springVelocity(m.end, m.endVelocity, m.endGoal, sides, 1, step);
    m.end += m.endVelocity * step;
    const response = m.open ? 0.42 : 0.31;
    m.travelVelocity = springVelocity(m.travel, m.travelVelocity, m.travelGoal, response, m.open ? 0.9 : 1, step);
    m.travel += m.travelVelocity * step;
    m.reference = toward(m.reference, m.fullDepth, 0.08, step);
    m.shiftX = toward(m.shiftX, 0, 0.08, step);
    m.shiftY = toward(m.shiftY, 0, 0.08, step);
}

function finishWhenStill(m) {
    const speed = Math.abs(m.startVelocity) + Math.abs(m.endVelocity) + Math.abs(m.travelVelocity);
    const away = Math.abs(m.travel - m.toTravel) + Math.abs(m.start - m.toStart) + Math.abs(m.end - m.toEnd);
    let arrived = m.travel < parked + 0.8;
    if (m.resizing) {
        m.reference = m.travel;
        arrived = m.resizeTime >= m.resizeDuration && m.content > 0.998;
    } else if (m.open) {
        m.near = away < 6 && speed < 150;
        const shift = Math.abs(m.shiftX) + Math.abs(m.shiftY);
        arrived = away + shift < 0.05 && speed < 1.5 && m.content > 0.998;
    }
    if (arrived && Math.abs(m.pull) < 0.04 && Math.abs(m.pullVelocity) < 1)
        place(m, m.toStart, m.toEnd, m.toTravel, m.open);
}

// Works out the outline: the visible depth, the free corners' radius, the join
// to the attached edge, the join to a screen edge beside the panel, and where
// the panel's own edge lies.
//
// A panel hanging from the bar starts at the bar's own corner, so its side join
// grows from `barCorner`. `attachedBySide` is for a panel whose attached edge
// takes that side join.
function outline(m, surfaceRadius, joinRadius, barCorner, attachedBySide) {
    // Eases to zero as the panel passes behind the edge.
    m.depth = m.travel;
    if (m.travel <= parked)
        m.depth = 0;
    else if (m.travel < 60)
        m.depth = 2 * Math.log(1 + Math.exp(m.travel / 2));
    const complete = ease(m.depth / Math.max(1, m.reference));
    const forming = 1 - complete;
    m.corner = surfaceRadius * (1 + 0.5 * forming + 1.17 * complete * forming);
    m.join = joinRadius * (1 + 1.375 * forming);
    const corner = Math.min(barCorner, m.join);
    m.wallJoin = corner + (m.join - corner) * (1 - Math.exp(-m.depth / 40));
    // A join adds depth to a panel shallower than its radius. The panel's edge
    // is set back by that much, so exactly `depth` shows.
    const k = attachedBySide ? m.wallJoin : m.join;
    const missing = k - m.depth;
    m.edgeDepth = missing <= 0 ? m.depth : m.depth - k + Math.sqrt(k * k - missing * missing);
}
