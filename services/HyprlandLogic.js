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
// use. `state` is as for coverage().
function windows(state) {
    const monitors = new Map((state?.monitors ?? []).map(monitor => [monitor?.id, monitor]));
    const shown = (state?.clients ?? []).filter(client => {
        const placed = client?.mapped !== false && client?.hidden !== true && client?.at && client?.size;
        return placed && (client.workspace?.id ?? 0) > 0 && monitors.has(client.monitor);
    });
    const layer = client => client.fullscreen > 0 ? 2 : client.floating ? 1 : 0;
    // Hyprland counts up from 0 for the window that had focus last.
    shown.sort((a, b) => layer(a) - layer(b) || b.focusHistoryID - a.focusHistoryID);
    return shown.map(client => {
        const usable = usableArea(monitors.get(client.monitor));
        return {
            address: client.address,
            title: client.title ?? "",
            workspace: client.workspace.id,
            focusOrder: client.focusHistoryID ?? 0,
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
