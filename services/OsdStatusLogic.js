.pragma library
.import "OsdRequests.js" as OsdRequests

// A script keeps its readout in $XDG_RUNTIME_DIR/minishell/osd/<key>.json and
// replaces the file atomically:
//   { "version": 1, "pid": 1234, "pidStart": 567890, "held": true,
//     "text": "Recording…", "icon": "mic", "monitor": "DP-1",
//     "holdMs": 3000, "updatedAt": 1732212345678 }
// A held readout stays while its owner process lives; `pidStart`, the
// process start time from /proc/<pid>/stat, keeps a reused PID from passing
// as the owner. A readout that is not held is the last one: it stays for
// `holdMs` from `updatedAt`, so one found after a restart has expired.

const defaultHoldMs = 3000;

// The status in `text`, or null when it is not a valid status.
function parse(text) {
    let value;
    try {
        value = JSON.parse(text);
    } catch (error) {
        return null;
    }
    if (!value || typeof value !== "object" || Array.isArray(value) || value.version !== 1)
        return null;
    if (!Number.isSafeInteger(value.pid) || value.pid <= 0 || typeof value.held !== "boolean")
        return null;
    if (!Number.isFinite(value.updatedAt))
        return null;
    const pidStart = value.pidStart === undefined ? -1 : value.pidStart;
    if (!Number.isSafeInteger(pidStart))
        return null;
    const holdMs = value.holdMs === undefined ? defaultHoldMs : value.holdMs;
    if (!Number.isInteger(holdMs) || holdMs < 500 || holdMs > 10000)
        return null;
    const request = OsdRequests.request({
        text: value.text,
        icon: value.icon,
        monitor: value.monitor
    });
    if (request === null)
        return null;
    return {
        pid: value.pid,
        pidStart,
        held: value.held,
        text: request.payload.text,
        icon: request.payload.iconName,
        monitor: request.monitorName,
        holdMs,
        updatedAt: value.updatedAt
    };
}

// The key a status file name gives, or "" when it names no valid key.
function keyFor(fileName) {
    const match = /^(.+)\.json$/.exec(String(fileName ?? ""));
    if (!match)
        return "";
    return OsdRequests.identifier(match[1], null) ?? "";
}

// The start time, field 22, of a /proc/<pid>/stat line, or -1.
function startTime(stat) {
    const text = String(stat ?? "");
    const end = text.lastIndexOf(")");
    if (end < 0)
        return -1;
    const fields = text.slice(end + 2).trim().split(/\s+/);
    const value = Number(fields[19]);
    return Number.isSafeInteger(value) ? value : -1;
}

// Whether the process whose stat line is `stat` is the status's owner.
function ownerAlive(status, stat) {
    if (!status || stat === null || stat === undefined)
        return false;
    const started = startTime(stat);
    if (started < 0)
        return false;
    return status.pidStart < 0 || status.pidStart === started;
}

// "hold" while the owner lives, "final" while a last readout is due, else "none".
function action(status, now, alive) {
    if (!status)
        return "none";
    if (status.held)
        return alive ? "hold" : "none";
    return now - status.updatedAt < status.holdMs ? "final" : "none";
}

// The time a last readout has left, at least the OSD's shortest hold.
function remainingMs(status, now) {
    return Math.max(500, Math.min(status.holdMs, Math.round(status.holdMs - (now - status.updatedAt))));
}

// Differs between statuses that look different on screen.
function signature(status) {
    return status ? JSON.stringify([status.text, status.icon, status.monitor]) : "";
}
