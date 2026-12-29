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
