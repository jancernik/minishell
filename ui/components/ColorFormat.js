.pragma library

// Colors are stored as #rrggbb, or #aarrggbb when not fully opaque.

function channel(value) {
    const hex = Math.round(Math.max(0, Math.min(1, value)) * 255).toString(16);
    return hex.length === 1 ? "0" + hex : hex;
}

function format(value) {
    const rgb = channel(value.r) + channel(value.g) + channel(value.b);
    const alpha = channel(value.a);
    return alpha === "ff" ? "#" + rgb : "#" + alpha + rgb;
}

// Accepts #rgb, #rrggbb and #aarrggbb with or without the leading #.
// Returns the normalized string, or "" when the text is not a color.
function normalize(text) {
    let hex = String(text).trim().replace(/^#/, "");
    if (/^[0-9a-fA-F]{3}$/.test(hex))
        hex = hex.split("").map(digit => digit + digit).join("");
    if (!/^([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(hex))
        return "";
    hex = hex.toLowerCase();
    return hex.length === 8 && hex.slice(0, 2) === "ff" ? "#" + hex.slice(2) : "#" + hex;
}
