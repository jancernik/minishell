.pragma library

// Turns UiLevelGraph's data into plot coordinates and SVG paths.

function clamp(value, low, high) {
    return Math.max(low, Math.min(high, value));
}

function fraction(value, low, high) {
    return high > low ? clamp((value - low) / (high - low), 0, 1) : 0;
}

// Time range of the points, or the explicit bounds when they are numbers.
function timeRange(points, from, to) {
    const times = points.map(point => point.t);
    const low = isFinite(from) ? from : Math.min(...times);
    const high = isFinite(to) ? to : Math.max(...times);
    return {
        from: isFinite(low) ? low : 0,
        to: isFinite(high) ? high : 0
    };
}

// Points sorted by time and mapped into a plot of { width, height, inset }.
// `inset` keeps a stroke of that half width inside the top and bottom edges.
// `levels` is { minimum, maximum }, and values outside it are clamped.
function coordinates(points, range, levels, plot) {
    const usable = Math.max(0, plot.height - plot.inset * 2);
    const valid = points.filter(point => isFinite(point.t) && isFinite(point.v));
    const sorted = valid.slice().sort((a, b) => a.t - b.t);
    return sorted.map(point => ({
                x: fraction(point.t, range.from, range.to) * plot.width,
                y: plot.inset + (1 - fraction(point.v, levels.minimum, levels.maximum)) * usable
            }));
}

function linePath(coords) {
    if (coords.length < 2)
        return "";
    return coords.map((point, index) => (index === 0 ? "M " : "L ") + point.x + " " + point.y).join(" ");
}

// The line closed down to the plot's bottom edge.
function areaPath(coords, height) {
    const line = linePath(coords);
    if (line === "")
        return "";
    const first = coords[0];
    const last = coords[coords.length - 1];
    return line + " L " + last.x + " " + height + " L " + first.x + " " + height + " Z";
}

// Bands as horizontal spans, clipped to the plot. Empty ones are dropped.
function bandSpans(bands, range, width) {
    return bands.map(band => {
        const left = fraction(band.from, range.from, range.to) * width;
        const right = fraction(band.to, range.from, range.to) * width;
        return {
            x: left,
            width: right - left
        };
    }).filter(span => span.width > 0);
}
