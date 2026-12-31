// The panel is the frame, so a page looks as it does in a tab: styles meant for app
// windows are switched off, and those meant for tabs are switched on.
const swaps = [[/\(display-mode:\s*standalone\)/g, "(max-width: 0px)"], [/\(display-mode:\s*browser\)/g, "(min-width: 0px)"]];

function visit(rules) {
    for (const rule of rules) {
        if (rule.media && /display-mode/.test(rule.media.mediaText))
            rule.media.mediaText = swaps.reduce((text, [from, to]) => text.replace(from, to), rule.media.mediaText);
        if (rule.cssRules)
            visit(rule.cssRules);
    }
}

function visitSheets() {
    for (const sheet of document.styleSheets) {
        try {
            visit(sheet.cssRules);
        } catch {
            // The rules of a sheet from another site cannot be read.
        }
    }
}

let watched = null;
function watchHead() {
    if (!document.head || document.head === watched)
        return;
    watched = document.head;
    new MutationObserver(visitSheets).observe(watched, { childList: true });
    visitSheets();
}
new MutationObserver(watchHead).observe(document.documentElement, { childList: true });
watchHead();
// A linked sheet has its rules only once it has loaded.
document.addEventListener("load", event => event.target.tagName === "LINK" && visitSheets(), true);
addEventListener("load", visitSheets);
