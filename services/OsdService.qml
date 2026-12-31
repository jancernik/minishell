pragma Singleton

import Quickshell
import qs.services
import "OsdRequests.js" as OsdRequests

// Routes feature and script requests to independent per-monitor OSDs. A view
// that already shows some readouts, such as the sound drawer showing volume,
// withholds their keys while it is up: those requests are accepted and not
// shown, and a withheld readout already on screen is withdrawn.
Singleton {
    id: root

    property var withheldKeys: ({})

    function withhold(owner: string, keys: var): void {
        root.withheldKeys = OsdRequests.withholding(root.withheldKeys, owner, keys);
        for (const surface of LiquidRegistry.surfaces) {
            const osd = root.osdFor(LiquidRegistry.monitorName(surface));
            if (osd && OsdRequests.withheld(root.withheldKeys, osd.currentKey))
                osd.withdraw();
        }
    }

    function isWithheld(key: string): bool {
        return OsdRequests.withheld(root.withheldKeys, key);
    }

    function osdFor(monitorName = ""): var {
        return LiquidRegistry.presentation("shell-osd", monitorName);
    }

    function showLevel(payload: var, monitorName = ""): bool {
        if (OsdRequests.withheld(root.withheldKeys, payload?.key))
            return true;
        const osd = root.osdFor(monitorName);
        return osd !== null && osd.showLevel(payload);
    }

    function showMessage(payload: var, monitorName = ""): bool {
        if (OsdRequests.withheld(root.withheldKeys, payload?.key))
            return true;
        const osd = root.osdFor(monitorName);
        return osd !== null && osd.showMessage(payload);
    }

    // Shows the devices of one direction of sound, "output" or "input", with the
    // mark going from one device to another. It stays while SoundPicker is active.
    function showDevices(kind: string, from: string, picked: string, monitorName = ""): bool {
        const osd = root.osdFor(monitorName);
        return osd !== null && osd.showDevices(kind, from, picked);
    }

    function showExternal(value: var): bool {
        const request = OsdRequests.request(value);
        if (request === null)
            return false;
        const osd = root.osdFor(request.monitorName);
        if (osd === null)
            return false;
        if (request.kind === "level")
            return request.held ? osd.holdLevel(request.payload) : osd.showLevel(request.payload);
        return request.held ? osd.holdMessage(request.payload) : osd.showMessage(request.payload);
    }

    function unlockExternal(key: string, monitorName = ""): bool {
        const scriptKey = OsdRequests.scriptKey(key);
        const osd = scriptKey === null ? null : root.osdFor(monitorName);
        return osd !== null && osd.unlockHeld(scriptKey);
    }

    function dismissExternal(key: string, monitorName = ""): bool {
        const scriptKey = OsdRequests.scriptKey(key);
        const osd = scriptKey === null ? null : root.osdFor(monitorName);
        return osd !== null && osd.dismissHeld(scriptKey);
    }

    function hide(monitorName = ""): bool {
        const osd = root.osdFor(monitorName);
        if (osd === null)
            return false;
        osd.hide();
        return true;
    }
}
