.pragma library

// NotificationUrgency values.
const Low = 0;
const Normal = 1;
const Critical = 2;

// Tags the specification allows, plus line breaks and common aliases.
const allowedTags = new Map([["b", "b"], ["strong", "b"], ["i", "i"], ["em", "i"], ["u", "u"], ["a", "a"], ["img", "img"], ["br", "br"]]);

// Markup outside the specification, dropped while its text is kept. Any
// other `<word` is ordinary text, such as `<name@example.org>`.
const knownTags = new Set(("span p div font s small big sub sup code pre tt blockquote ul ol li h1 h2 h3 h4 h5 h6 hr " + "html body head table tr td th strike del ins mark q cite abbr center script style").split(" "));

const linkSchemes = /^(https?|file|mailto):/i;

function escapeText(text) {
    return String(text ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// `&` that starts no character reference is text.
function escapeAmpersands(text) {
    return text.replace(/&(?!(#\d+|#x[0-9a-fA-F]+|[a-zA-Z][a-zA-Z0-9]*);)/g, "&amp;");
}

function attribute(attributes, name) {
    const match = new RegExp("\\b" + name + "\\s*=\\s*(\"([^\"]*)\"|'([^']*)'|([^\\s>]+))", "i").exec(attributes);
    if (!match)
        return null;
    return match[2] ?? match[3] ?? match[4] ?? "";
}

function decodeEntities(text) {
    return String(text).replace(/&(#\d+|#x[0-9a-fA-F]+|amp|lt|gt|quot|apos);/g, (whole, name) => {
        if (name[0] === "#") {
            const code = name[1] === "x" ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10);
            return code <= 0x10ffff ? String.fromCodePoint(code) : "\ufffd";
        }
        return {
            amp: "&",
            lt: "<",
            gt: ">",
            quot: "\"",
            apos: "'"
        }[name];
    });
}

// The `file:` URL of an absolute path. Characters such as `#` are encoded, so
// they stay part of the path.
function fileUrl(path) {
    return "file://" + path.split("/").map(encodeURIComponent).join("/");
}

// Images must be local files.
function localImage(source) {
    const path = decodeEntities(source ?? "");
    if (path.startsWith("file://"))
        return path;
    return path.startsWith("/") ? fileUrl(path) : "";
}

// Browsers that do not see the origin hint open the body with a line holding
// only a link to the site. Returns that site and the body without it.
function splitOrigin(body) {
    const source = String(body ?? "");
    const match = /^\s*<a\s[^>]*href="([^"]*)"[^>]*>([^<]*)<\/a>[ \t]*(?:\r?\n|$)/i.exec(source);
    const site = match ? decodeEntities(match[2]).trim() : "";
    if (!/^[\w.-]+(?::\d+)?$/.test(site) || !decodeEntities(match[1]).includes(site))
        return {
            origin: "",
            body: source
        };
    return {
        origin: site,
        body: source.slice(match[0].length)
    };
}

// The body as Qt StyledText: the specification's tags kept with safe
// attributes, other known tags dropped, everything else shown as text, and
// line breaks kept. Blank lines are dropped, so a clamped body shows text.
function sanitizeBody(body) {
    const source = String(body ?? "").replace(/\r\n?/g, "\n").replace(/\n\s*\n/g, "\n").trim();
    const tag = /<\s*(\/?)\s*([a-zA-Z][a-zA-Z0-9]*)((?:\s[^<>]*)?)\/?\s*>/y;
    const open = [];
    let output = "";
    let text = "";
    const flush = () => {
        output += escapeAmpersands(text).replace(/>/g, "&gt;").replace(/\n/g, "<br>");
        text = "";
    };
    let index = 0;
    while (index < source.length) {
        const character = source[index];
        if (character !== "<") {
            text += character;
            index++;
            continue;
        }
        tag.lastIndex = index;
        const match = tag.exec(source);
        const name = match ? match[2].toLowerCase() : "";
        if (!match || (!allowedTags.has(name) && !knownTags.has(name))) {
            text += "&lt;";
            index++;
            continue;
        }
        index = tag.lastIndex;
        flush();
        const closing = match[1] === "/";
        const kind = allowedTags.get(name);
        if (!kind)
            continue;
        if (kind === "br") {
            output += "<br>";
        } else if (kind === "img") {
            if (closing)
                continue;
            const image = localImage(attribute(match[3], "src"));
            const alt = attribute(match[3], "alt") ?? "";
            const altText = escapeText(decodeEntities(alt));
            output += image ? `<img src="${escapeText(image)}" alt="${altText}">` : escapeAmpersands(alt);
        } else if (closing) {
            const at = open.lastIndexOf(kind);
            if (at < 0)
                continue;
            for (const inner of open.splice(at).reverse())
                output += "</" + inner + ">";
        } else if (kind === "a") {
            const href = decodeEntities(attribute(match[3], "href") ?? "").trim();
            if (!linkSchemes.test(href))
                continue;
            output += "<a href=\"" + escapeText(href) + "\">";
            open.push("a");
        } else {
            output += "<" + kind + ">";
            open.push(kind);
        }
    }
    flush();
    for (const inner of open.reverse())
        output += "</" + inner + ">";
    return output;
}

// Milliseconds a popup stays up, or 0 when it waits for the user. Critical
// popups never expire; -1 asks for the default of the urgency.
function popupTimeout(urgency, expireTimeout, defaults) {
    if (urgency === Critical)
        return 0;
    const timeout = Math.round(Number(expireTimeout));
    if (timeout === 0)
        return 0;
    if (timeout > 0)
        return timeout;
    return Math.max(0, urgency === Low ? defaults.low : defaults.normal);
}

// The common non-standard `value` hint, 0..100, or -1.
function progress(hints) {
    const value = Number(hints?.value);
    if (!Number.isFinite(value) || hints?.value === undefined || hints?.value === null)
        return -1;
    return Math.max(0, Math.min(100, Math.round(value)));
}

// Sound setting values to freedesktop theme sound names.
const themeSounds = {
    message: "message-new-instant",
    bell: "bell",
    complete: "complete",
    information: "dialog-information",
    warning: "dialog-warning"
};

// The command for a sound setting value: a theme sound, "file" for `file`,
// or "none".
function settingSound(choice, file) {
    if (choice === "file")
        return file ? ["canberra-gtk-play", "-f", file] : null;
    const name = themeSounds[choice];
    return name ? ["canberra-gtk-play", "-i", name] : null;
}

// The command that plays the sound a notification asks for, else
// `fallback`, or null when it suppresses sounds.
function soundCommand(hints, fallback) {
    if (hints?.["suppress-sound"])
        return null;
    const file = localPath(hints?.["sound-file"]);
    if (file !== "")
        return ["canberra-gtk-play", "-f", file];
    const name = String(hints?.["sound-name"] ?? "");
    return name !== "" ? ["canberra-gtk-play", "-i", name] : fallback ?? null;
}

// The host of an origin such as "https://chat.example.com:8443", in lower case.
function siteHost(origin) {
    return String(origin ?? "").toLowerCase().replace(/^[a-z][a-z0-9+.-]*:\/\//, "").replace(/[:/].*$/, "");
}

// The address of the most recently focused window whose class matches one of
// `names`, a desktop entry or app name, or "". A web app's own window comes
// first when `origin`, the site that sent the notification, has one.
function appWindow(clients, names, origin) {
    const wanted = (names ?? []).map(name => String(name ?? "").toLowerCase()).filter(name => name !== "");
    const matches = client => [client?.class, client?.initialClass].some(value => {
            const windowClass = String(value ?? "").toLowerCase();
            return windowClass !== "" && wanted.some(name => windowClass === name || windowClass.endsWith("." + name));
        });
    // Chromium names the window of a web app "<browser>-<host>_<path>-<profile>".
    const site = siteHost(origin);
    const showsSite = client => site !== "" && String(client?.class ?? "").toLowerCase().includes(`-${site}_`);
    const recent = (clients ?? []).slice().sort((a, b) => a?.focusHistoryID - b?.focusHistoryID);
    const own = recent.filter(showsSite);
    const found = own.length > 0 ? own : recent.filter(matches);
    return found.length > 0 ? String(found[0].address) : "";
}

// The key that groups an app's notifications.
function appKey(entry) {
    return String(entry.desktopEntry || entry.appName || "").toLowerCase();
}

// Entries as [{ key, entries }], newest first, with each group at the place of
// its first entry. With `order`, a list of entry keys, entries follow it, and
// the ones it leaves out are not shown.
function group(entries, order) {
    const groups = [];
    const byKey = new Map();
    let sorted = (entries ?? []).slice().sort((a, b) => b.time - a.time);
    if (order) {
        const place = new Map(order.map((key, index) => [key, index]));
        sorted = sorted.filter(entry => place.has(entry.key)).sort((a, b) => place.get(a.key) - place.get(b.key));
    }
    for (const entry of sorted) {
        const key = appKey(entry);
        if (!byKey.has(key)) {
            const added = {
                key: key,
                entries: []
            };
            byKey.set(key, added);
            groups.push(added);
        }
        byKey.get(key).entries.push(entry);
    }
    return groups;
}

// The popups that leave a stack of `limit`, given newest first. A critical one
// is pushed out only by newer critical ones, and one the user is answering
// stays. The newest of the others always shows.
function overflow(popups, limit) {
    const urgent = popups.filter(entry => entry.urgency === Critical && !entry.replying);
    const others = popups.filter(entry => entry.urgency !== Critical && !entry.replying);
    const answered = popups.length - urgent.length - others.length;
    const room = Math.max(1, limit - answered - Math.min(limit, urgent.length));
    return urgent.slice(limit).concat(others.slice(room));
}

const storedFields = ["key", "serverId", "processId", "appName", "appIcon", "desktopEntry", "origin", "summary", "body", "urgency", "image", "time", "seen"];

// History records for the newest `limit` entries that are not transient.
// Images held only in memory are dropped.
function serialize(entries, limit) {
    const newestFirst = (entries ?? []).filter(entry => !entry.isTransient).sort((a, b) => b.time - a.time);
    const kept = newestFirst.slice(0, Math.max(0, limit));
    return kept.map(entry => {
        const record = {};
        for (const field of storedFields)
            record[field] = entry[field];
        if (!String(record.image ?? "").startsWith("file:"))
            record.image = "";
        return record;
    });
}

// Records from a history file, skipping malformed ones.
function restore(text) {
    let records;
    try {
        records = JSON.parse(text);
    } catch (error) {
        return [];
    }
    if (!Array.isArray(records))
        return [];
    const valid = record => record && typeof record.key === "string" && record.key !== "" && Number.isFinite(record.time);
    return records.filter(valid).map(record => ({
                key: record.key,
                serverId: Number(record.serverId) || 0,
                processId: Number(record.processId) || 0,
                appName: String(record.appName ?? ""),
                appIcon: String(record.appIcon ?? ""),
                desktopEntry: String(record.desktopEntry ?? ""),
                origin: String(record.origin ?? ""),
                summary: String(record.summary ?? ""),
                body: String(record.body ?? ""),
                urgency: [Low, Normal, Critical].includes(record.urgency) ? record.urgency : Normal,
                image: String(record.image ?? ""),
                time: record.time,
                seen: record.seen !== false
            }));
}

// The filesystem path of a `file:` URL or absolute path, else "".
function localPath(source) {
    const text = String(source ?? "");
    let path = text;
    if (text.startsWith("file://")) {
        try {
            path = decodeURIComponent(text.slice("file://".length));
        } catch (error) {
            return "";
        }
    }
    return path.startsWith("/") && !path.includes("\n") ? path : "";
}

// Distinct local files that restored records show, such as a browser's
// temporary site icon.
function recordFiles(records) {
    const paths = new Set();
    for (const record of records ?? []) {
        for (const source of [record.appIcon, record.image]) {
            const path = localPath(source);
            if (path)
                paths.add(path);
        }
    }
    return [...paths];
}

// `records` without the icons and images whose files are not in `existing`.
function withoutMissingFiles(records, existing) {
    const present = new Set(existing ?? []);
    const kept = source => {
        const path = localPath(source);
        return path === "" || present.has(path) ? source : "";
    };
    return (records ?? []).map(record => Object.assign({}, record, {
            appIcon: kept(record.appIcon),
            image: kept(record.image)
        }));
}

// A short age: "now", "5m", "3h", "2d".
function age(time, now) {
    const minutes = Math.floor(Math.max(0, now - time) / 60000);
    if (minutes < 1)
        return "now";
    if (minutes < 60)
        return minutes + "m";
    const hours = Math.floor(minutes / 60);
    return hours < 24 ? hours + "h" : Math.floor(hours / 24) + "d";
}
