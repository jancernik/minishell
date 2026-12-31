.pragma library

// Every icon the shell draws. Indicators pick state variants by name, and OSD
// scripts may use any name.
const glyphs = {
    wifi: "󰤨",
    "wifi-good": "󰤥",
    "wifi-fair": "󰤢",
    "wifi-weak": "󰤟",
    "wifi-disconnected": "󰤯",
    "wifi-off": "󰤮",
    bluetooth: "󰂯",
    "bluetooth-connected": "󰂱",
    "bluetooth-discovering": "󰂰",
    "bluetooth-off": "󰂲",
    headphones: "󰋋",
    mouse: "󰍽",
    keyboard: "󰌌",
    speaker: "󰓃",
    volume: "󰕾",
    "volume-low": "󰕿",
    "volume-medium": "󰖀",
    mute: "󰖁",
    brightness: "󰃠",
    mic: "󰍬",
    "mic-mute": "󰍭",
    bell: "󰂚",
    power: "󰐥",
    restart: "󰑓",
    lock: "󰌾",
    logout: "󰍃",
    check: "󰄬",
    close: "󰅖",
    chevron: "󰅂",
    more: "󰇙",
    refresh: "󰑓",
    device: "󰓃",
    error: "󰀪",
    image: "󰋩",
    battery: "󰂁",
    wired: "󰈀",
    search: "󰍉",
    undo: "󰕍",
    palette: "󰏘",
    dock: "󱔓",
    workspaces: "󰇘",
    corner: "󰘇",
    motion: "󰥛",
    bug: "󰃤",
    "keep-awake": "󰅶",
    airplane: "󰀝",
    "power-saver": "󰌪",
    "power-balanced": "󰗑",
    "power-performance": "󱓞",
    display: "󰍹",
    application: "󰣆",
    gamepad: "󰊗",
    phone: "󰄜",
    laptop: "󰌢",
    printer: "󰐪",
    vpn: "󰖂",
    plus: "󰐕",
    web: "󰖟",
    copy: "󰆏",
    settings: "󰒓",
    screenshot: "󰹑",
    suspend: "󰤄",
    back: "󰅁"
};

const batteryGlyphs = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
const chargingGlyphs = ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"];
for (let step = 0; step < 10; ++step) {
    glyphs[`battery-${(step + 1) * 10}`] = batteryGlyphs[step];
    glyphs[`battery-charging-${(step + 1) * 10}`] = chargingGlyphs[step];
}

function glyph(name) {
    return glyphs[name] || "";
}

function names() {
    return Object.keys(glyphs);
}
