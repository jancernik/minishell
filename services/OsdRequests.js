.pragma library

function text(value, limit) {
    if (typeof value !== "string")
        return null;
    const normalized = value.replace(/\s+/g, " ").trim();
    if (!normalized)
        return null;
    const characters = Array.from(normalized);
    return characters.length > limit ? characters.slice(0, limit - 1).join("") + "…" : normalized;
}

function identifier(value, fallback) {
    if (value === undefined)
        return fallback;
    if (typeof value !== "string")
        return null;
    const normalized = value.trim();
    return normalized.length > 0 && normalized.length <= 64 && !/[\r\n]/.test(normalized) ? normalized : null;
}

function scriptKey(value) {
    const key = identifier(value, null);
    return key === null ? null : "script:" + key;
}

function request(value) {
    if (!value || typeof value !== "object" || Array.isArray(value))
        return null;
    const kind = value.kind === undefined ? "message" : value.kind;
    if (kind !== "message" && kind !== "level")
        return null;
    const key = identifier(value.key, "default");
    const group = value.group === undefined || value.group === "" ? "" : identifier(value.group, null);
    const monitorName = value.monitor === undefined ? "" : typeof value.monitor === "string" ? value.monitor.trim() : null;
    const iconName = value.icon === undefined ? "" : typeof value.icon === "string" ? value.icon.trim() : null;
    const holdMs = value.holdMs;
    if (key === null || group === null || monitorName === null || iconName === null || iconName.length > 64)
        return null;
    if (value.hold !== undefined && typeof value.hold !== "boolean")
        return null;
    if (holdMs !== undefined && (!Number.isInteger(holdMs) || holdMs < 500 || holdMs > 10000))
        return null;
    if (kind === "message") {
        const message = text(value.text, 512);
        const direction = value.scrollDirection;
        if (message === null || direction !== undefined && direction !== "top-to-bottom" && direction !== "bottom-to-top")
            return null;
        return {
            kind,
            monitorName,
            held: value.hold === true,
            payload: {
                key: "script:" + key,
                text: message,
                iconName,
                cycleGroup: group ? "script:" + group : "",
                scrollDirection: direction,
                holdMs
            }
        };
    }
    const label = text(value.label, 64);
    if (label === null || !Number.isFinite(value.value))
        return null;
    const valueText = value.valueText === undefined ? "" : text(value.valueText, 32);
    if (valueText === null)
        return null;
    return {
        kind,
        monitorName,
        held: value.hold === true,
        payload: {
            key: "script:" + key,
            label,
            iconName,
            value: value.value,
            valueText,
            holdMs
        }
    };
}

// Whether `key` is withheld by any owner in `owners`, an object of key lists.
function withheld(owners, key) {
    if (!key)
        return false;
    return Object.keys(owners).some(owner => owners[owner].includes(key));
}

// `owners` with `owner` withholding `keys`; an empty list removes the owner.
function withholding(owners, owner, keys) {
    const next = Object.assign({}, owners);
    if (Array.isArray(keys) && keys.length > 0)
        next[owner] = keys.slice();
    else
        delete next[owner];
    return next;
}
