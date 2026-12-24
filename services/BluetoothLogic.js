.pragma library

// Devices are plain objects with BlueZ's fields: name, deviceName, address, icon, connected, paired,
// bonded, state, batteryAvailable, battery.

// BluetoothDeviceState values.
const Disconnected = 0;
const Connected = 1;
const Disconnecting = 2;
const Connecting = 3;

const addressPattern = /^([0-9a-f]{2}[:_-]){5}[0-9a-f]{2}$/i;

function known(device) {
    return Boolean(device && (device.paired || device.bonded));
}

function linked(device) {
    return Boolean(device && (device.connected || device.state === Disconnecting));
}

// BlueZ falls back to the address when a device has no name.
function label(device) {
    for (const text of [device?.name, device?.deviceName]) {
        const trimmed = String(text ?? "").trim();
        if (trimmed !== "" && !addressPattern.test(trimmed))
            return trimmed;
    }
    return "";
}

// "connected", "known" or "nearby"; "" for a device the drawer leaves out.
// While Bluetooth is off, only known devices are listed, all as "known".
function section(device, powered) {
    if (!device)
        return "";
    if (!powered)
        return known(device) ? "known" : "";
    if (linked(device))
        return "connected";
    if (known(device))
        return "known";
    return label(device) !== "" ? "nearby" : "";
}

const sectionOrder = ["connected", "known", "nearby"];

// Devices in display order, as { device, section }, grouped by section and
// sorted by name within it, with the address breaking ties.
function arrange(devices, powered) {
    const entries = [];
    for (const device of devices ?? []) {
        const name = section(device, powered);
        if (name !== "")
            entries.push({
                device: device,
                section: name
            });
    }
    entries.sort((a, b) => {
        const bySection = sectionOrder.indexOf(a.section) - sectionOrder.indexOf(b.section);
        if (bySection !== 0)
            return bySection;
        const byName = label(a.device).localeCompare(label(b.device));
        return byName !== 0 ? byName : String(a.device.address).localeCompare(String(b.device.address));
    });
    return entries;
}

function count(entries, name) {
    return entries.filter(entry => entry.section === name).length;
}

// BlueZ icon names (freedesktop device icons) to shell glyphs.
function deviceIcon(icon) {
    const name = String(icon ?? "");
    if (name === "audio-headset" || name === "audio-headphones")
        return "headphones";
    if (name.startsWith("audio-"))
        return "speaker";
    if (name === "input-keyboard")
        return "keyboard";
    if (name === "input-mouse" || name === "input-tablet")
        return "mouse";
    if (name === "input-gaming")
        return "gamepad";
    if (name === "phone")
        return "phone";
    if (name === "computer")
        return "laptop";
    if (name.startsWith("video-") || name === "camera-video")
        return "display";
    if (name === "printer")
        return "printer";
    return "bluetooth";
}

function batteryPercent(device) {
    if (!device?.batteryAvailable || !Number.isFinite(device.battery))
        return -1;
    return Math.round(Math.max(0, Math.min(1, device.battery)) * 100);
}

function batteryIcon(percent) {
    if (percent < 0)
        return "";
    return "battery-" + Math.max(10, Math.min(100, Math.ceil(percent / 10) * 10));
}

function busy(device) {
    return Boolean(device && (device.state === Connecting || device.state === Disconnecting || device.pairing));
}

// The drawer's list: a title before each section, then its devices, keyed
// by address. Nearby always has a title while Bluetooth is on.
function listEntries(arranged, powered) {
    const entries = [];
    let last = "";
    for (const item of arranged) {
        if (item.section !== last) {
            entries.push({
                key: "title:" + item.section,
                kind: "title",
                section: item.section
            });
            last = item.section;
        }
        entries.push({
            key: String(item.device.address),
            kind: "device",
            section: item.section
        });
    }
    if (powered && last !== "nearby")
        entries.push({
            key: "title:nearby",
            kind: "title",
            section: "nearby"
        });
    return entries;
}
