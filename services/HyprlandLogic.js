.pragma library

// Maps each monitor's name to whether a window in fullscreen mode 2 covers its
// active workspace or its open special workspace. `state` holds the answers of
// `hyprctl -j clients` and `hyprctl -j monitors` as { clients, monitors }, and
// any other shape gives null. Mode 1, maximized, leaves the top layer in view,
// though Hyprland's workspace fullscreen flag counts it.
function coverage(state) {
    if (!Array.isArray(state?.clients) || !Array.isArray(state?.monitors))
        return null;
    const fullscreen = state.clients.filter(client => client?.fullscreen === 2);
    const workspaces = new Set(fullscreen.map(client => client.workspace?.id));
    const covered = {};
    for (const monitor of state.monitors) {
        const special = monitor?.specialWorkspace?.id ?? 0;
        const specialCovered = special !== 0 && workspaces.has(special);
        covered[monitor.name] = workspaces.has(monitor?.activeWorkspace?.id) || specialCovered;
    }
    return covered;
}

// The ids of the workspaces that hold a window, in order. Special workspaces
// are left out.
function occupied(state) {
    const ids = (state?.clients ?? []).map(client => client?.workspace?.id ?? 0);
    return [...new Set(ids)].filter(id => id > 0).sort((a, b) => a - b);
}

// The windows on ordinary workspaces, from the lowest to the topmost. `area` is
// each one's place as fractions of the part of its monitor that windows can
// use. `latest` marks the one a workspace gives the focus to. `state` is as for
// coverage().
function windows(state) {
    const monitors = new Map((state?.monitors ?? []).map(monitor => [monitor?.id, monitor]));
    const shown = (state?.clients ?? []).filter(client => {
        const placed = client?.mapped !== false && client?.hidden !== true && client?.at && client?.size;
        return placed && (client.workspace?.id ?? 0) > 0 && monitors.has(client.monitor);
    });
    const layer = client => client.fullscreen > 0 ? 2 : client.floating ? 1 : 0;
    // Hyprland counts up from 0 for the window that had focus last.
    shown.sort((a, b) => layer(a) - layer(b) || b.focusHistoryID - a.focusHistoryID);
    const latest = new Map();
    for (const client of shown) {
        const best = latest.get(client.workspace.id);
        if (best === undefined || client.focusHistoryID < best.focusHistoryID)
            latest.set(client.workspace.id, client);
    }
    return shown.map(client => {
        const usable = usableArea(monitors.get(client.monitor));
        return {
            address: client.address,
            title: client.title ?? "",
            workspace: client.workspace.id,
            fullscreen: client.fullscreen === 2,
            latest: latest.get(client.workspace.id) === client,
            x: (client.at[0] - usable.x) / usable.width,
            y: (client.at[1] - usable.y) / usable.height,
            width: client.size[0] / usable.width,
            height: client.size[1] / usable.height
        };
    });
}

// A monitor's rectangle without the space its bars reserve, in layout pixels.
function usableArea(monitor) {
    const scale = monitor?.scale || 1;
    const turned = (monitor?.transform ?? 0) % 2 === 1;
    const [left, top, right, bottom] = monitor?.reserved ?? [0, 0, 0, 0];
    const width = (turned ? monitor.height : monitor.width) / scale;
    const height = (turned ? monitor.width : monitor.height) / scale;
    return {
        x: monitor.x + left,
        y: monitor.y + top,
        width: Math.max(1, width - left - right),
        height: Math.max(1, height - top - bottom)
    };
}

// The Lua call that sets the workspace animation as it is now, from the answer
// of `hyprctl -j animations`. Empty when it is off, inherited or unknown, or
// when a name holds anything a quoted Lua string could not.
function workspaceAnimation(answer) {
    const animation = answer?.[0]?.find?.(entry => entry?.name === "workspaces");
    if (!animation?.enabled || !animation.overridden || !(animation.speed > 0))
        return "";
    const plain = text => /^[\w .%-]*$/.test(text ?? "");
    if (!plain(animation.bezier) || !plain(animation.style))
        return "";
    const values = [`speed = ${animation.speed}`, `bezier = "${animation.bezier}"`, `style = "${animation.style}"`];
    return `hl.animation({ leaf = "workspaces", enabled = true, ${values.join(", ")} })`;
}

// Lua that goes to a workspace without its animation, once. Hyprland reads the
// animation again while it switches, so it gets it back a moment later.
function instantSwitch(workspaceId, animation) {
    const off = 'hl.animation({ leaf = "workspaces", enabled = false })';
    const focus = `hl.dispatch(hl.dsp.focus({ workspace = ${workspaceId} }))`;
    return `${off} ${focus} hl.timer(function() ${animation} end, { timeout = 60, type = "oneshot" })`;
}

// The number in a key binding's event for this shell, or 0 for any other event.
function workspaceKey(data) {
    const match = /^minishell-workspace:([1-9])$/.exec(data ?? "");
    return match ? Number(match[1]) : 0;
}

// How windows are drawn, from the answers of `hyprctl -j getoption` in the order
// of `styleOptions`. `blur` is how far the background is blurred, in layout
// pixels, or 0. It is the deviation of the Gaussian that comes closest.
function windowStyle(options) {
    const values = {};
    for (const option of options ?? [])
        values[option?.option] = option?.int ?? option?.float ?? option?.bool ?? option?.gradient;
    const value = (name, fallback) => values[name] ?? fallback;
    const blurred = value("decoration:blur:enabled", false);
    return {
        rounding: value("decoration:rounding", 0),
        borderWidth: value("general:border_size", 0),
        activeBorder: borderColor(value("general:col.active_border", "")),
        inactiveBorder: borderColor(value("general:col.inactive_border", "")),
        blur: blurred ? value("decoration:blur:size", 0) * Math.pow(2, value("decoration:blur:passes", 0)) / 2 : 0,
        contrast: blurred ? value("decoration:blur:contrast", 1) : 1
    };
}

const styleOptions = ["decoration:rounding", "general:border_size", "general:col.active_border", "general:col.inactive_border", "decoration:blur:enabled", "decoration:blur:size", "decoration:blur:passes", "decoration:blur:contrast"];

// The first color of a border as #aarrggbb. Hyprland leaves out leading zeros.
function borderColor(gradient) {
    const match = /^([0-9a-f]{1,8})( |$)/i.exec(gradient ?? "");
    return match ? "#" + match[1].padStart(8, "0") : "#00000000";
}
