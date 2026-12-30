.pragma library
.import "IndicatorLogic.js" as IndicatorLogic

// Wi-Fi networks are plain objects with Quickshell's fields: name, signalStrength (0..1), security, known,
// connected, state.

// ConnectionState values.
const Connecting = 1;
const Connected = 2;
const Disconnecting = 3;

// WifiSecurityType values that need no password.
const Owe = 9;
const Open = 10;
const UnknownSecurity = 11;

// ConnectionFailReason values.
const NoSecrets = 1;

function percent(network) {
    return Math.round(Math.max(0, Math.min(1, Number(network?.signalStrength) || 0)) * 100);
}

function signalIcon(network) {
    return IndicatorLogic.network("wifi", percent(network)).icon;
}

function secured(network) {
    return ![Owe, Open, UnknownSecurity].includes(network?.security);
}

function linked(network) {
    return Boolean(network && (network.connected || network.state === Disconnecting));
}

function busy(network) {
    return Boolean(network && (network.state === Connecting || network.state === Disconnecting));
}

// Whether the network has a profile from before. NetworkManager saves one as
// soon as a first join starts; `joining` names the networks that are at it.
function saved(network, joining) {
    return Boolean(network?.known) && !(joining ?? []).includes(network.name);
}

// Joining needs a password only for a secured network without a profile.
function needsPassword(network, joining) {
    return secured(network) && !saved(network, joining);
}

// Ranks for the visible networks: earlier ranks are kept, and networks that
// appear later follow, strongest first. A list ranked once stays still while
// signal strengths wander.
function rank(networks, previous) {
    const ranks = Object.assign({}, previous ?? {});
    let next = Object.values(ranks).reduce((highest, value) => Math.max(highest, value + 1), 0);
    const ranked = name => Object.prototype.hasOwnProperty.call(ranks, name);
    const fresh = (networks ?? []).filter(network => network && !ranked(network.name));
    fresh.sort((a, b) => percent(b) - percent(a) || String(a.name).localeCompare(String(b.name)));
    for (const network of fresh)
        ranks[network.name] = next++;
    return ranks;
}

// A first join that is being stopped was never connected.
function section(network, joining) {
    const stopping = !network.connected && (joining ?? []).includes(network.name);
    if (linked(network) && !stopping)
        return "connected";
    return saved(network, joining) ? "saved" : "other";
}

const sectionOrder = ["connected", "saved", "other"];

// Visible networks as { network, section }: the joined one under
// "connected", then those with a profile under "saved" and the rest under
// "other", each in rank order.
function arrange(networks, ranks, joining) {
    const entries = (networks ?? []).filter(network => network && String(network.name ?? "") !== "").map(network => ({
                network: network,
                section: section(network, joining)
            }));
    const order = entry => ranks?.[entry.network.name] ?? Number.MAX_SAFE_INTEGER;
    entries.sort((a, b) => {
        const bySection = sectionOrder.indexOf(a.section) - sectionOrder.indexOf(b.section);
        return bySection || order(a) - order(b) || percent(b.network) - percent(a.network);
    });
    return entries;
}

// The drawer's list. `state` holds: wifi (an adapter exists), wifiOn,
// arranged (from arrange), othersOpen (other networks are shown), wired (a
// wired device exists), wiredLink (a cable is in), wiredConnected, tailscale
// (Tailscale is installed), profiles (every saved Wi-Fi profile) and
// profilesOpen. Other networks, then saved profiles, come last, so showing
// them moves nothing above.
function listEntries(state) {
    const entries = [];
    const add = (key, kind, section) => entries.push({
            key: key,
            kind: kind,
            section: section
        });
    let last = "";
    const title = section => {
        if (section !== last)
            add("title:" + section, "title", section);
        last = section;
    };
    const wifiShown = state.wifi && state.wifiOn;
    const arranged = wifiShown ? state.arranged ?? [] : [];
    for (const item of arranged.filter(item => item.section !== "other")) {
        title(item.section);
        add("wifi:" + item.network.name, "wifi", item.section);
    }
    if (state.wired && !state.wifi && state.wiredConnected) {
        title("connected");
        add("wired", "wired", "connected");
    }
    if (state.wired && state.wiredLink && (state.wifi || !state.wiredConnected)) {
        title("connections");
        add("wired", "wired", "connections");
    }
    if (state.tailscale) {
        title("connections");
        add("tailscale", "tailscale", "connections");
    }
    if (wifiShown) {
        title("other");
        if (state.othersOpen) {
            for (const item of arranged.filter(item => item.section === "other"))
                add("wifi:" + item.network.name, "wifi", "other");
            add("hidden", "hidden", "other");
        }
    }
    const profiles = wifiShown ? state.profiles ?? [] : [];
    if (profiles.length > 0) {
        title("profiles");
        if (state.profilesOpen) {
            for (const profile of profiles)
                add("profile:" + profile.uuid, "profile", "profiles");
        }
    }
    return entries;
}

// Saved profiles with those in range first, keeping their order otherwise.
function profileOrder(profiles, networks) {
    const near = new Set((networks ?? []).map(network => network?.name));
    const inRange = (profiles ?? []).filter(profile => near.has(profile.name));
    return inRange.concat((profiles ?? []).filter(profile => !near.has(profile.name)));
}

// The title over wired and VPN rows.
function connectionsTitle(entries) {
    const kinds = (entries ?? []).filter(entry => entry.section === "connections").map(entry => entry.kind);
    const wired = kinds.includes("wired");
    const vpn = kinds.includes("tailscale");
    if (wired && vpn)
        return "Wired and VPN";
    return wired ? "Wired" : "VPN";
}

function speedText(megabits) {
    if (!(megabits > 0))
        return "";
    if (megabits >= 1000)
        return Number((megabits / 1000).toFixed(1)) + " Gb/s";
    return megabits + " Mb/s";
}

function wiredDetail(connected, megabits) {
    if (!connected)
        return "Not connected";
    return speedText(megabits) || "Connected";
}

// "password" when a join with a password failed for want of the right one.
function failureKind(reason, withPassword) {
    return withPassword || reason === NoSecrets ? "password" : "connect";
}

// Failures by network name without those that pass by themselves. A wrong
// password stays until it is edited.
function lastingFailures(failures) {
    const lasting = {};
    for (const [name, kind] of Object.entries(failures ?? {})) {
        if (kind === "password")
            lasting[name] = kind;
    }
    return lasting;
}

// The first IPv4 address in `nmcli -g IP4.ADDRESS` output, without its prefix.
function firstAddress(text) {
    const line = String(text ?? "").split("\n").map(part => part.trim()).find(part => part !== "") ?? "";
    return line.split("|")[0].split("/")[0].trim();
}

// `tailscale status --json` output to { running, address }, or null.
function tailscaleState(text) {
    try {
        const status = JSON.parse(text);
        const addresses = status?.Self?.TailscaleIPs ?? [];
        return {
            running: status?.BackendState === "Running",
            address: addresses.find(address => !address.includes(":")) ?? addresses[0] ?? ""
        };
    } catch (error) {
        return null;
    }
}

// `nmcli -g connection.uuid,connection.id,802-11-wireless.ssid connection
// show` output for several profiles, one blank-line-separated block each, to
// [{ uuid, name }] by name. The name is the SSID, else the profile name.
function wifiProfiles(text) {
    const unescape = value => value.replace(/\\(.)/g, "$1");
    const profiles = [];
    for (const block of String(text ?? "").split(/\n\s*\n/)) {
        const [uuid, id, ssid] = block.split("\n").map(line => unescape(line.trim()));
        const name = ssid || id || "";
        if (/^[0-9a-fA-F-]{36}$/.test(uuid ?? "") && name !== "")
            profiles.push({
                uuid: uuid,
                name: name
            });
    }
    return profiles.sort((a, b) => a.name.localeCompare(b.name));
}
