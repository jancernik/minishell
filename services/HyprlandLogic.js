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
    const ids = new Set(fullscreen.map(client => client.workspace?.id));
    // Special workspaces have no id, only a name.
    const names = new Set(fullscreen.map(client => client.workspace?.name));
    const covered = {};
    for (const monitor of state.monitors) {
        const special = monitor?.specialWorkspace?.name ?? "";
        const specialCovered = special !== "" && names.has(special);
        covered[monitor.name] = ids.has(monitor?.activeWorkspace?.id) || specialCovered;
    }
    return covered;
}

// The ids of the workspaces that hold a window, in order. Special workspaces
// are left out.
function occupied(state) {
    const ids = (state?.clients ?? []).map(client => client?.workspace?.id ?? 0);
    return [...new Set(ids)].filter(id => id > 0).sort((a, b) => a - b);
}

// The monitors that show a workspace without a number, by name. A named
// workspace has a negative id or none. `state` is as for coverage().
function unnumberedMonitors(state) {
    const unnumbered = (state?.monitors ?? []).filter(monitor => !(monitor?.activeWorkspace?.id > 0));
    return unnumbered.map(monitor => monitor?.name ?? "");
}

// The monitors with a special workspace open, by name. `state` is as for coverage().
function specialMonitors(state) {
    const special = (state?.monitors ?? []).filter(monitor => monitor?.specialWorkspace?.name);
    return special.map(monitor => monitor.name ?? "");
}

// What a sound key's binding reported: `kind` "output" or "input" with the number
// of the press, `kind` "done" when the key was let go, or null.
function soundKey(data) {
    const match = /^minishell-sound:(?:(output|input):([1-9]\d{0,8})|done)$/.exec(data ?? "");
    if (!match)
        return null;
    return match[1] ? {
        kind: match[1],
        press: Number(match[2])
    } : {
        kind: "done",
        press: 0
    };
}
