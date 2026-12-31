.pragma library
.import "Lists.js" as Lists

function nameOf(node) {
    return node?.description?.trim() || node?.nickname?.trim() || node?.name?.trim() || "Audio device";
}

function compareDevices(left, right) {
    const labelOrder = nameOf(left).localeCompare(nameOf(right));
    return labelOrder || (left.name || "").localeCompare(right.name || "");
}

function devices(nodes, isSink) {
    return nodes.filter(node => node && !node.isStream && node.audio && node.isSink === isSink).sort(compareDevices);
}

// A built-in card names its devices after its controller chip, as in "HD Audio
// Controller Speaker" and "HD Audio Controller Digital Microphone". The words
// such a device shares with another one in `all` say nothing, so they are left
// out. Other devices start with a brand and keep their full name.
function shortName(node, all) {
    const name = nameOf(node);
    const builtIn = candidate => !["USB", "Bluetooth"].includes(connection(candidate));
    if (!builtIn(node))
        return name;
    const words = name.split(" ");
    let shared = 0;
    for (const other of (all ?? []).filter(builtIn)) {
        const theirs = nameOf(other).split(" ");
        if (nameOf(other) === name)
            continue;
        let count = 0;
        while (count < words.length - 1 && count < theirs.length - 1 && words[count] === theirs[count])
            ++count;
        shared = Math.max(shared, count);
    }
    return shared < 2 ? name : words.slice(shared).join(" ");
}

// The name of `node`, numbered when others in `nodes` have the same one. `all`
// holds both outputs and inputs.
function label(node, nodes, all) {
    const name = shortName(node, all);
    const matches = nodes.filter(candidate => shortName(candidate, all) === name);
    const index = matches.indexOf(node);
    return matches.length < 2 || index < 0 ? name : `${name} (${index + 1})`;
}

function next(nodes, current) {
    if (!current || nodes.length < 2)
        return null;
    const index = nodes.indexOf(current);
    return index < 0 ? null : nodes[(index + 1) % nodes.length];
}

function percent(volume) {
    return Math.max(0, Math.min(100, Math.round(volume * 100)));
}

function iconName(isSource, muted, percent) {
    if (muted || percent <= 0)
        return isSource ? "mic-mute" : "mute";
    if (isSource)
        return "mic";
    if (percent < 33)
        return "volume-low";
    if (percent < 66)
        return "volume-medium";
    return "volume";
}

function property(node, key) {
    const value = node?.properties?.[key];
    return value === undefined || value === null ? "" : String(value);
}

// How a device connects, from its node properties: "Bluetooth", "HDMI",
// "USB" or "" when unknown or built in.
function connection(node) {
    const name = node?.name || "";
    if (name.startsWith("bluez_") || property(node, "device.api") === "bluez5")
        return "Bluetooth";
    if (/hdmi|displayport/i.test(name) || /hdmi|displayport/i.test(property(node, "device.profile.description")))
        return "HDMI";
    return property(node, "device.bus") === "usb" ? "USB" : "";
}

// Registry icon for a device. The form factor is used when the device
// reports one; otherwise the connection decides.
function deviceIcon(node, isSink) {
    const form = property(node, "device.form-factor");
    if (form === "headset" || form === "headphone" || form === "handset")
        return isSink ? "headphones" : "mic";
    if (!isSink)
        return "mic";
    if (["speaker", "portable", "hifi", "car"].includes(form))
        return "speaker";
    if (connection(node) === "HDMI")
        return "display";
    return connection(node) === "Bluetooth" ? "headphones" : "speaker";
}

// Application playback streams, one group per application in name order.
// An application often opens several streams; they share one volume.
// Playback streams feed a sink, so PipeWire marks them as sink streams. Their
// properties, and with them the application name, arrive once tracked.
function streamGroups(nodes) {
    const groups = [];
    for (const node of nodes) {
        const mediaClass = property(node, "media.class");
        if (!node?.isStream || !node.isSink || (mediaClass !== "" && mediaClass !== "Stream/Output/Audio"))
            continue;
        const label = property(node, "application.name") || nameOf(node);
        const group = groups.find(candidate => candidate.label === label);
        if (group)
            group.nodes.push(node);
        else
            groups.push({
                label,
                nodes: [node]
            });
    }
    return groups.sort((left, right) => left.label.localeCompare(right.label));
}

// A group's level is its loudest stream; it is muted only when all are.
function groupVolume(group) {
    const volumes = group.nodes.map(node => node.audio?.volume).filter(Number.isFinite);
    return volumes.length > 0 ? Math.max(...volumes) : 0;
}

function groupMuted(group) {
    return group.nodes.length > 0 && group.nodes.every(node => node.audio?.muted === true);
}

// OSD keys of the audio readouts: "volume", "microphone", "output", "input".
// Views that show audio themselves withhold these.
function osdKey(kind) {
    return "audio-" + kind;
}

function osdKeys() {
    return ["volume", "microphone", "output", "input"].map(osdKey);
}

function sameGroups(left, right) {
    const sameGroup = (group, index) => {
        const other = right[index];
        return group.label === other.label && Lists.same(group.nodes, other.nodes);
    };
    return left.length === right.length && left.every(sameGroup);
}

// A Bluetooth headset microphone reaches apps through a loopback source
// ("bluez_input.AA:BB:…"). Its level is not on that node: while the mic is
// active it is on the hardware input ("bluez_input.AA_BB_….0"), and while it
// is idle on the headset's input route. Quickshell reaches neither, but
// WirePlumber does, given the hardware input or, when there is none, the
// loopback. Returns the node to set through WirePlumber, or null for any
// other device.
function wirePlumberTarget(node, nodes) {
    const name = node?.name || "";
    if (!name.startsWith("bluez_input.") || !name.includes(":"))
        return null;
    const prefix = name.replace(/:/g, "_") + ".";
    return nodes.find(candidate => candidate !== node && (candidate?.name || "").startsWith(prefix)) ?? node;
}
