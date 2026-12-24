.pragma library

const positionNames = {
    2: ["Left", "Right"],
    3: ["Left", "Center", "Right"]
};

// Maps each connector to its name in the brightness rows. A built-in panel is Built-in; the
// other displays are named by their place left to right, then top to
// bottom, when there are two or three of them, else by connector. A single
// display has no name. `screens` are { name, x, y }.
function displayNames(devices, screens) {
    const names = {};
    const list = devices ?? [];
    if (list.length < 2) {
        for (const device of list)
            names[device.connector] = "";
        return names;
    }
    const place = connector => (screens ?? []).find(screen => screen.name === connector) ?? null;
    const external = [];
    for (const device of list) {
        if (/^(eDP|LVDS|DSI)/.test(device.connector))
            names[device.connector] = "Built-in";
        else
            external.push(device);
    }
    external.sort((a, b) => {
        const first = place(a.connector);
        const second = place(b.connector);
        if (!first || !second)
            return String(a.connector).localeCompare(String(b.connector));
        return first.x - second.x || first.y - second.y;
    });
    const words = positionNames[external.length];
    external.forEach((device, index) => {
        names[device.connector] = words ? words[index] : device.connector;
    });
    return names;
}

// The level shown for all displays: the mean of the known ones, or -1.
// `levels` are shown levels, -1 where unknown.
function sharedLevel(levels) {
    const values = (levels ?? []).filter(value => Number.isInteger(value) && value >= 0);
    if (values.length === 0)
        return -1;
    return Math.round(values.reduce((sum, value) => sum + value, 0) / values.length);
}

function sameDisplays(a, b) {
    if (!a || !b || a.length !== b.length)
        return false;
    return a.every((display, index) => display.id === b[index].id && display.connector === b[index].connector);
}

// Maps each reported connector to its level, or null while unknown.
function levelMap(devices) {
    const levels = {};
    for (const device of devices ?? [])
        levels[device.connector] = Number.isInteger(device.value) ? device.value : null;
    return levels;
}

// Requested levels that the measured ones have not reached yet.
function unreported(pending, levels) {
    const rest = {};
    for (const [connector, level] of Object.entries(pending ?? {})) {
        if (levels?.[connector] !== level)
            rest[connector] = level;
    }
    return rest;
}

function shownLevel(measured, requested) {
    if (Number.isInteger(requested))
        return requested;
    return Number.isInteger(measured) ? measured : -1;
}

function osdKeys(devices) {
    return ["brightness:all", "keyboard"].concat((devices ?? []).map(device => "brightness:" + device.connector));
}

// A keyboard backlight step as text, or "–" while unknown.
function keyboardText(level, maximum) {
    if (!Number.isInteger(level) || level < 0 || !(maximum > 0))
        return "–";
    if (level === 0)
        return "Off";
    const names = {
        1: ["On"],
        2: ["Low", "High"],
        3: ["Low", "Medium", "High"]
    }[maximum];
    return names ? names[level - 1] : Math.round(level / maximum * 100) + "%";
}

// Keyboard backlight steps as segment choices, or none when there are too many.
function keyboardChoices(maximum) {
    if (!(maximum > 0) || maximum > 3)
        return [];
    return Array.from({
        length: maximum + 1
    }, (unused, level) => ({
                label: keyboardText(level, maximum),
                value: level
            }));
}

// A keyboard backlight step for the narrow OSD value column.
function keyboardStep(level, maximum) {
    if (!Number.isInteger(level) || level < 0 || level > maximum)
        return "–";
    if (maximum > 3)
        return String(Math.round(level / maximum * 100));
    return level === 0 || maximum === 1 ? keyboardText(level, maximum) : level + "/" + maximum;
}

// A sysfs integer such as "3\n", else -1.
function keyboardValue(text) {
    const line = String(text ?? "").trim();
    return /^\d+$/.test(line) ? Number(line) : -1;
}

// `rfkill -J` output to whether every radio is soft blocked, or null.
function airplane(text) {
    try {
        const report = JSON.parse(text);
        const radios = Object.values(report).find(Array.isArray) ?? [];
        if (radios.length === 0)
            return null;
        return radios.every(radio => radio.soft === "blocked");
    } catch (error) {
        return null;
    }
}

// Commands for the session actions. Hyprland's Lua configuration takes Lua
// dispatchers, and hyprshutdown, when installed, closes applications before
// Hyprland exits.
const sessionCommands = {
    lock: ["loginctl", "lock-session"],
    suspend: ["systemctl", "suspend"],
    restart: ["systemctl", "reboot"],
    powerOff: ["systemctl", "poweroff"],
    logOut: ["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && exec hyprshutdown; exec hyprctl dispatch 'hl.dsp.exit()'"]
};
