.pragma library

// Rules for web panels: which browser and window belong to a panel, how large a
// panel is, and when a browser that ended starts again.

// Black around the page inside its panel, except towards the edge it hangs from.
const margin = 14;
const contactMargin = 2;
// A browser that ran this long, in milliseconds, ended for a reason of its own.
const steadyAfter = 60000;
const retryDelays = [300, 2000, 5000];
// A key held longer than this, in milliseconds, only peeks.
const peekAfter = 250;

// Panels with the same profile share a browser.
function profileOf(panel) {
    return panel.profile || panel.name;
}

function profiles(panels) {
    return [...new Set(panels.map(profileOf))];
}

// The part of a window's app id that Chromium makes from the address it opened. It
// leaves out who logs in, and replaces what a file's name cannot have.
function appIdFor(url) {
    const parts = /^\w+:\/\/(?:[^\/?#]*@)?([^\/:?#]+)(?::\d+)?([^?#]*)/.exec(url);
    if (!parts)
        return "";
    return `${parts[1].toLowerCase()}_${(parts[2] || "/").replace(/["*\/:<>?\\|]/g, "_")}`;
}

// Whether a window with this app id can show `url`.
function fits(appId, url) {
    return appIdFor(url) !== "" && appId.includes(appIdFor(url));
}

// Whether an app id is made from an address, as the ones of pages are.
function isPageWindow(appId) {
    return /^[^-]+-.+_.*-/.test(appId);
}

// The page that a new window belongs to: the one of `pages`, as { name, url }, with
// the longest address the app id fits, or null.
function pageFor(appId, pages) {
    const fitting = pages.filter(page => fits(appId, page.url));
    return fitting.sort((left, right) => appIdFor(right.url).length - appIdFor(left.url).length)[0] ?? null;
}

// The name of the first of `panels` that shows a page of `host`, or "".
function panelAt(panels, host) {
    const shows = panel => host !== "" && appIdFor(panel.url).startsWith(`${host.toLowerCase()}_`);
    return panels.find(shows)?.name ?? "";
}

// `percent` of `length`, with a rest that splits evenly, so what is centered in it
// starts on a whole pixel.
function centeredLength(length, percent) {
    return Math.round(length) - 2 * Math.round(length * (1 - percent / 100) / 2);
}

// The size of `panel` on a scene whose bar ends at `inset`.
function panelSize(panel, width, height, inset) {
    return {
        width: centeredLength(width, panel.width),
        height: centeredLength(height - inset, panel.height)
    };
}

// The margins of the page inside its panel.
function pageMargins(edge) {
    return {
        left: edge === "left" ? contactMargin : margin,
        right: edge === "right" ? contactMargin : margin,
        top: edge === "top" ? contactMargin : margin,
        bottom: edge === "bottom" ? contactMargin : margin
    };
}

// What follows a browser that ended after `ran` milliseconds, with `failures` quick
// ends before it: the new count and the wait until it starts again, or -1 to stop.
function afterEnd(ran, failures) {
    const count = ran >= steadyAfter ? 0 : failures;
    return {
        failures: count + 1,
        delay: count < retryDelays.length ? retryDelays[count] : -1
    };
}

// What a browser is called in a message, from its command.
function browserName(command) {
    const name = command.split("/").pop().replace(/[-_](stable|browser)$/, "").replace(/[-_]/g, " ");
    return name.charAt(0).toUpperCase() + name.slice(1);
}
