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

// Hyprland gives windows sizes of zero and less on a workspace that is split very
// often. A picture of one can make the graphics driver use up all memory. The limit
// is far above zero, as a window can shrink before its new size is known.
const smallestWindow = 48;

// How many display pixels the pictures of one monitor's windows can have in all.
// That is about 27 windows as large as a 2560 x 1440 screen. A window counts for at
// least `smallestPicture`, so many small ones are limited too. No picture is wider
// or higher than a graphics card can hold.
const picturePixels = 100e6;
const smallestPicture = 1e6;
const longestPicture = 16384;

// The addresses of the clients that get a picture: those used last, as long as they
// fit in `picturePixels` on their monitor. `monitors` maps ids to monitors.
function pictured(clients, monitors) {
    const spent = new Map();
    const chosen = new Set();
    for (const client of clients.slice().sort((a, b) => a.focusHistoryID - b.focusHistoryID)) {
        const scale = monitors.get(client.monitor)?.scale || 1;
        const sides = client.size.map(side => side * scale);
        const total = (spent.get(client.monitor) ?? 0) + Math.max(smallestPicture, sides[0] * sides[1]);
        if (Math.max(...sides) > longestPicture || total > picturePixels)
            continue;
        spent.set(client.monitor, total);
        chosen.add(client.address);
    }
    return chosen;
}

// The windows on ordinary workspaces, from the lowest to the topmost, without
// those smaller than `smallestWindow`. `x`, `y`, `width` and `height` are fractions
// of the part of its monitor that windows can use. `latest` marks the one a
// workspace gives the focus to, `shown` those whose workspace a monitor shows, and
// `pictured` those that can have a picture.
// `state` is as for coverage().
function windows(state) {
    const monitors = new Map((state?.monitors ?? []).map(monitor => [monitor?.id, monitor]));
    const shown = (state?.clients ?? []).filter(client => {
        const placed = client?.mapped !== false && client?.hidden !== true && client?.at && client?.size;
        const visible = placed && Math.min(...client.size) >= smallestWindow;
        return visible && (client.workspace?.id ?? 0) > 0 && monitors.has(client.monitor);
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
    const withPicture = pictured(shown, monitors);
    const active = new Set((state?.monitors ?? []).map(monitor => monitor?.activeWorkspace?.id));
    return shown.map(client => {
        const usable = usableArea(monitors.get(client.monitor));
        return {
            address: client.address,
            title: client.title ?? "",
            workspace: client.workspace.id,
            fullscreen: client.fullscreen === 2,
            latest: latest.get(client.workspace.id) === client,
            shown: active.has(client.workspace.id),
            pictured: withPicture.has(client.address),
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

// The tag of a window that hangs from the bar as a panel, with a border that
// touches the bar.
const panelTag = "minishell-panel";

// The panels of the open special workspaces, as { monitor, x, y, width } in
// layout pixels of their monitor. `y` is the bar's lower edge, and the sides
// include the border. `state` is as for coverage().
function specialPanels(state) {
    const panels = [];
    for (const monitor of state?.monitors ?? []) {
        const name = monitor?.specialWorkspace?.name;
        const windows = (state?.clients ?? []).filter(client => {
            const placed = client?.mapped !== false && client?.hidden !== true && client?.at && client?.size;
            const tagged = (client?.tags ?? []).some(tag => tag.replace(/\*$/, "") === panelTag);
            return name && placed && tagged && !client.fullscreen && client.workspace?.name === name;
        });
        if (windows.length === 0)
            continue;
        const top = usableArea(monitor).y;
        const border = Math.max(0, Math.min(...windows.map(client => client.at[1])) - top);
        const left = Math.min(...windows.map(client => client.at[0])) - border;
        const right = Math.max(...windows.map(client => client.at[0] + client.size[0])) + border;
        panels.push({
            monitor: monitor.name ?? "",
            x: left - monitor.x,
            y: top - monitor.y,
            width: right - left
        });
    }
    return panels;
}

// Lua that turns the workspace animations off, and Lua that sets them as they
// are now, as { off, restore }. `answer` is that of `hyprctl -j animations`, and
// `options` are as for windowStyle(), as one of them turns every animation off.
// Null when they are off, inherited or unknown, or when a name holds anything
// a quoted Lua string could not.
function workspaceAnimation(answer, options) {
    if ((options ?? []).some(option => option?.option === "animations:enabled" && option.bool === false))
        return null;
    const find = leaf => answer?.[0]?.find?.(entry => entry?.name === leaf);
    const main = find("workspaces");
    if (!main?.enabled || !main.overridden)
        return null;
    // These follow "workspaces" unless they are set themselves.
    const sides = ["workspacesIn", "workspacesOut"].map(find).filter(entry => entry?.enabled && entry.overridden);
    const shown = [main].concat(sides);
    const plain = text => /^[\w .%-]*$/.test(text ?? "");
    if (!shown.every(entry => entry.speed > 0 && plain(entry.bezier) && plain(entry.style)))
        return null;
    const off = entry => `hl.animation({ leaf = "${entry.name}", enabled = false })`;
    const restore = entry => {
        const values = [`speed = ${entry.speed}`, `bezier = "${entry.bezier}"`, `style = "${entry.style}"`];
        return `hl.animation({ leaf = "${entry.name}", enabled = true, ${values.join(", ")} })`;
    };
    return {
        off: shown.map(off).join(" "),
        restore: shown.map(restore).join(" ")
    };
}

// Lua that goes to a workspace without its animation, once. `animation` is as
// workspaceAnimation() gives it. Hyprland reads the animation again while it
// switches, so it gets it back a moment later.
function instantSwitch(workspaceId, animation) {
    const focus = `hl.dispatch(hl.dsp.focus({ workspace = ${workspaceId} }))`;
    return `${animation.off} ${focus} hl.timer(function() ${animation.restore} end, { timeout = 60, type = "oneshot" })`;
}

// Lua that lets windows on hidden workspaces draw. Hyprland tells them that they
// are suspended, and most then stop. Resizing one by nothing takes that back until
// the next change of workspace. It would also cut the size that a pseudo-tiled
// window remembers down to its tile, so those are tiled for that moment. Hyprland
// does not say which they are, but they change size when that is turned off. One
// that fits its tile exactly does not, and stays tiled.
function wakeWindows(addresses) {
    const valid = addresses.filter(address => /^0x[0-9a-f]+$/.test(address ?? ""));
    if (valid.length === 0)
        return "";
    return `for _, address in ipairs({ ${valid.map(address => `"${address}"`).join(", ")} }) do
        local name = "address:" .. address
        local window = hl.get_window(name)
        if window and window.fullscreen == 0 then
            local before = window.size
            hl.dispatch(hl.dsp.window.pseudo({ action = "disable", window = name }))
            local tiled = window.size
            hl.dispatch(hl.dsp.window.resize({ x = 0, y = 0, relative = true, window = name }))
            if tiled.x ~= before.x or tiled.y ~= before.y then
                hl.dispatch(hl.dsp.window.pseudo({ action = "enable", window = name }))
            end
        end
    end`;
}

// The holders of something after `owner` takes it or gives it back.
function holders(current, owner, taken) {
    const others = current.filter(other => other !== owner);
    return taken ? others.concat([owner]) : others;
}

// The number in a key binding's event for this shell, or 0 for any other event.
function workspaceKey(data) {
    const match = /^minishell-workspace:([1-9])$/.exec(data ?? "");
    return match ? Number(match[1]) : 0;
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

const styleOptions = ["animations:enabled", "decoration:rounding", "general:border_size", "general:col.active_border", "general:col.inactive_border", "decoration:blur:enabled", "decoration:blur:size", "decoration:blur:passes", "decoration:blur:contrast"];

// The first color of a border as #aarrggbb. Hyprland leaves out leading zeros.
function borderColor(gradient) {
    const match = /^([0-9a-f]{1,8})( |$)/i.exec(gradient ?? "");
    return match ? "#" + match[1].padStart(8, "0") : "#00000000";
}
