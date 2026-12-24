.pragma library

// What a click on a bar indicator does. It closes the drawer already showing
// this indicator's pane and otherwise shows that pane, opening the drawer if
// needed. An indicator without a pane does nothing.
function clickAction(open, activePaneId, paneId) {
    if (!paneId)
        return "none";
    return open && activePaneId === paneId ? "hide" : "show";
}

// The pane `delta` steps from `current` in `order`, the bar's order, stopping
// at either end. A pane missing from the order steps from the first.
function stepPane(order, current, delta) {
    const panes = order ?? [];
    if (panes.length === 0)
        return "";
    const index = panes.indexOf(current);
    if (index < 0)
        return panes[0];
    return panes[Math.max(0, Math.min(panes.length - 1, index + delta))];
}

// Wheel travel towards a pane step: a notch is 120, and a touchpad adds
// smaller deltas until they reach it. Scrolling down, or a negative
// horizontal delta, steps right. Returns the step and the travel left over.
function wheelStep(travel, delta) {
    const total = travel + delta;
    if (Math.abs(total) < 120)
        return {
            steps: 0,
            travel: total
        };
    return {
        steps: total < 0 ? 1 : -1,
        travel: 0
    };
}
