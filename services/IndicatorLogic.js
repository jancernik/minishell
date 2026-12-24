.pragma library
.import "AudioLogic.js" as AudioLogic

// Indicator states use the debug mock's vocabulary, so a mocked value replaces
// a live one directly. Icons are names from IconGlyphs.js.
// Dimmed states mean the feature is switched off; low states need attention.

const wifiSteps = ["wifi-weak", "wifi-fair", "wifi-good", "wifi"];

function network(state, strength) {
    if (state === "wired")
        return {
            icon: "wired",
            dimmed: false
        };
    if (state === "off")
        return {
            icon: "wifi-off",
            dimmed: true
        };
    if (state !== "wifi" || strength < 0)
        return {
            icon: "wifi-disconnected",
            dimmed: false
        };
    const step = Math.min(wifiSteps.length - 1, Math.max(0, Math.floor(strength / 25)));
    return {
        icon: wifiSteps[step],
        dimmed: false
    };
}

function bluetooth(state) {
    if (state === "off")
        return {
            icon: "bluetooth-off",
            dimmed: true
        };
    if (state === "connected" || state === "discovering")
        return {
            icon: `bluetooth-${state}`,
            dimmed: false
        };
    return {
        icon: "bluetooth",
        dimmed: false
    };
}

// Discharging rounds down, so a draining battery never looks fuller than it is.
// A discharging battery at or below lowThreshold percent is low.
function battery(percent, charging, lowThreshold = 20) {
    const step = charging ? Math.ceil(percent / 10) : Math.floor(percent / 10) + 1;
    const level = Math.min(10, Math.max(1, step)) * 10;
    return {
        icon: charging ? `battery-charging-${level}` : `battery-${level}`,
        dimmed: false,
        low: !charging && percent <= lowThreshold
    };
}

// mode is the battery.percentage setting: "always", "low" or "never".
function batteryPercentVisible(mode, low) {
    return mode === "always" || (mode === "low" && low);
}

function audio(isSource, muted, percent) {
    return {
        icon: AudioLogic.iconName(isSource, muted, percent),
        dimmed: false
    };
}

// Every state each indicator can show, for previews.
function catalog() {
    const groups = [];
    const group = title => groups.push({
            title,
            states: []
        });
    const add = (label, presentation) => groups[groups.length - 1].states.push(Object.assign({
            label
        }, presentation));

    group("Network");
    add("Wired", network("wired", 100));
    add("Strong", network("wifi", 100));
    add("Good", network("wifi", 60));
    add("Fair", network("wifi", 40));
    add("Weak", network("wifi", 10));
    add("Disconnected", network("none", -1));
    add("Off", network("off", -1));

    group("Bluetooth");
    add("Idle", bluetooth("idle"));
    add("Connected", bluetooth("connected"));
    add("Discovering", bluetooth("discovering"));
    add("Off", bluetooth("off"));

    group("Volume");
    add("High", audio(false, false, 80));
    add("Medium", audio(false, false, 50));
    add("Low", audio(false, false, 20));
    add("Muted", audio(false, true, 50));

    group("Microphone");
    add("On", audio(true, false, 80));
    add("Muted", audio(true, true, 80));

    group("Battery");
    for (let level = 10; level <= 100; level += 10)
        add(level + "%", battery(level - 5, false));

    group("Charging");
    for (let level = 10; level <= 100; level += 10)
        add(level + "%", battery(level, true));

    return groups;
}
