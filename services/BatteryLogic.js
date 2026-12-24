.pragma library

// History rows are UPower's GetHistory replies, [time in seconds, percent,
// state], in any order.

// UPowerDeviceState values, which UPower's history states share.
const Unknown = 0;
const Charging = 1;
const Discharging = 2;
const Empty = 3;
const FullyCharged = 4;
const PendingCharge = 5;
const PendingDischarge = 6;

function plugged(state) {
    return state === Charging || state === FullyCharged || state === PendingCharge;
}

// The header's state line.
function stateText(state, onBattery) {
    if (state === Charging)
        return "Charging";
    if (state === FullyCharged)
        return "Fully charged";
    if (state === PendingCharge || (!onBattery && state !== Discharging))
        return "Plugged in";
    return "On battery";
}

// "3 h 40 min", "25 min", or "" for no estimate.
function duration(seconds) {
    if (!(seconds > 0))
        return "";
    const minutes = Math.max(1, Math.round(seconds / 60));
    const hours = Math.floor(minutes / 60);
    const rest = minutes % 60;
    if (hours === 0)
        return rest + " min";
    return rest === 0 ? hours + " h" : hours + " h " + rest + " min";
}

// The estimate beside the percentage: time left, time to full, or "".
function estimate(state, timeToEmpty, timeToFull) {
    if (state === Discharging || state === PendingDischarge) {
        const left = duration(timeToEmpty);
        return left ? left + " left" : "";
    }
    if (state === Charging) {
        const full = duration(timeToFull);
        return full ? full + " to full" : "";
    }
    return "";
}

// Known samples in time order. Unknown rows mark gaps, such as the machine
// being off, and carry no level.
function samples(rows) {
    const complete = row => Array.isArray(row) && row.length >= 3;
    const usable = row => complete(row) && row[2] !== Unknown && isFinite(row[0]) && isFinite(row[1]);
    const sample = row => ({
                t: Number(row[0]),
                v: Number(row[1]),
                state: Number(row[2])
            });
    return (rows ?? []).filter(usable).map(sample).sort((a, b) => a.t - b.t);
}

// Graph points from `from` to `now`: the level carried in from before the
// window, every sample inside it, and the current level at `now`.
function points(known, from, now, current) {
    const result = [];
    const before = known.filter(sample => sample.t <= from);
    if (before.length > 0)
        result.push({
            t: from,
            v: before[before.length - 1].v
        });
    for (const sample of known) {
        if (sample.t > from && sample.t <= now)
            result.push({
                t: sample.t,
                v: sample.v
            });
    }
    if (isFinite(current) && result.length > 0)
        result.push({
            t: now,
            v: current
        });
    return result;
}

// Spans while plugged in, from samples in time order. The last one runs to
// `now` while still plugged in, else to its last plugged-in sample.
function bands(known, from, now, pluggedNow) {
    const result = [];
    let start = NaN;
    let lastPlugged = NaN;
    for (const sample of known) {
        if (plugged(sample.state))
            lastPlugged = Math.max(from, Math.min(now, sample.t));
        const time = Math.max(from, Math.min(now, sample.t));
        if (plugged(sample.state) && isNaN(start)) {
            start = time;
        } else if (!plugged(sample.state) && !isNaN(start)) {
            if (time > start)
                result.push({
                    from: start,
                    to: time
                });
            start = NaN;
        }
    }
    const end = pluggedNow ? now : lastPlugged;
    if (!isNaN(start) && end > start)
        result.push({
            from: start,
            to: end
        });
    return result.filter(band => band.to > from);
}

// The last time the battery reached full, in seconds, or NaN.
function lastFull(known) {
    for (let index = known.length - 1; index >= 0; --index) {
        if (known[index].state === FullyCharged) {
            let first = index;
            while (first > 0 && known[first - 1].state === FullyCharged)
                --first;
            return known[first].t;
        }
    }
    return NaN;
}

function hourText(date, twelveHour) {
    const hours = date.getHours();
    if (!twelveHour)
        return String(hours).padStart(2, "0") + ":00";
    return (hours % 12 || 12) + (hours < 12 ? " AM" : " PM");
}

// Labels under a graph of the last `hours` hours: `count` evenly spaced
// hours, the last reading Now.
function labels(now, hours, count, twelveHour) {
    const result = [];
    for (let index = 0; index < count; ++index) {
        if (index === count - 1) {
            result.push("Now");
            continue;
        }
        const back = hours * (count - 1 - index) / (count - 1);
        result.push(hourText(new Date((now - back * 3600) * 1000), twelveHour));
    }
    return result;
}

// A time of day, or the weekday too when it was not today.
function whenText(seconds, now, twelveHour) {
    if (!isFinite(seconds))
        return "";
    const date = new Date(seconds * 1000);
    const today = new Date(now * 1000);
    const hours = date.getHours();
    const minutes = String(date.getMinutes()).padStart(2, "0");
    const twelve = (hours % 12 || 12) + ":" + minutes + (hours < 12 ? " AM" : " PM");
    const time = twelveHour ? twelve : String(hours).padStart(2, "0") + ":" + minutes;
    if (date.toDateString() === today.toDateString())
        return time;
    const yesterday = new Date(today);
    yesterday.setDate(today.getDate() - 1);
    if (date.toDateString() === yesterday.toDateString())
        return "Yesterday " + time;
    const weekdays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    return weekdays[date.getDay()] + " " + time;
}

// The UPower object path for a device's native path, such as BAT0.
function devicePath(nativePath) {
    const name = String(nativePath ?? "").replace(/[^A-Za-z0-9_]/g, "_");
    return name ? "/org/freedesktop/UPower/devices/battery_" + name : "";
}

// `busctl --json=short` GetHistory output to rows, or [].
function historyRows(text) {
    try {
        const reply = JSON.parse(text);
        return Array.isArray(reply?.data?.[0]) ? reply.data[0] : [];
    } catch (error) {
        return [];
    }
}
