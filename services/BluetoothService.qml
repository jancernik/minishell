pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "BluetoothLogic.js" as BluetoothLogic
import "Lists.js" as Lists

// The default Bluetooth adapter and its devices for the Bluetooth drawer.
// Connect and pair attempts that end without success are remembered for a
// while, so their rows can say so. Passkey confirmation is left to the
// system's pairing agent.
Singleton {
    id: root

    // Quickshell's type information names this property's type without its
    // namespace, so qmllint cannot resolve it.
    readonly property var adapter: Bluetooth.defaultAdapter // qmllint disable unresolved-type
    readonly property bool available: adapter !== null
    // BluetoothAdapterState: Disabled, Enabled, Enabling, Disabling, Blocked.
    readonly property int adapterState: adapter?.state ?? 0
    // BlueZ reports power in two properties; either one counts.
    readonly property bool powered: available && (adapter.enabled || adapterState === 1)
    readonly property bool switchedOn: adapterState === 1 || adapterState === 2
    readonly property bool blocked: adapterState === 4
    readonly property bool discovering: powered && adapter.discovering
    // The members of Quickshell's ObjectModel are invisible to qmllint 6.12,
    // which reports `values` as missing.
    readonly property var liveDevices: Bluetooth.devices.values // qmllint disable missing-property
    // Replaced only when the devices change, so rows are not rebuilt.
    property var devices: []
    // address: "connect" or "pair", for attempts that just failed.
    property var failures: ({})
    property var attempts: ({})
    property var scanners: []
    readonly property bool wantsScan: scanners.length > 0 && powered
    // BlueZ tracks discovery per client, so only a scan started here can be stopped here.
    property bool scanStarted: false
    // Set while rfkill unblocks the radio for a pending switch-on.
    property bool enableAfterUnblock: false

    onLiveDevicesChanged: {
        const next = liveDevices ?? [];
        if (!Lists.same(root.devices, next))
            root.devices = next;
    }
    onWantsScanChanged: root.applyScan()
    onAdapterStateChanged: {
        if (root.enableAfterUnblock && root.adapterState === 0) {
            root.enableAfterUnblock = false;
            root.adapter.enabled = true;
        }
    }

    function setEnabled(on: bool): void {
        if (!root.available)
            return;
        if (on && root.blocked) {
            root.enableAfterUnblock = true;
            Quickshell.execDetached(["rfkill", "unblock", "bluetooth"]);
            return;
        }
        root.enableAfterUnblock = false;
        root.adapter.enabled = on;
    }

    function failure(device: var): string {
        return root.failures[device?.address ?? ""] ?? "";
    }

    function setFailure(address: string, action: string): void {
        const next = Object.assign({}, root.failures);
        if (action === "")
            delete next[address];
        else
            next[address] = action;
        root.failures = next;
        if (action !== "")
            failureExpiry.restart();
    }

    function attempt(device: var, action: string): void {
        root.attempts[device.address] = action;
        root.setFailure(device.address, "");
    }

    function connect(device: var): void {
        if (!device || BluetoothLogic.busy(device))
            return;
        root.attempt(device, "connect");
        device.connect();
    }

    function disconnect(device: var): void {
        if (!device)
            return;
        delete root.attempts[device.address];
        device.disconnect();
    }

    function pair(device: var): void {
        if (!device || device.pairing)
            return;
        root.attempt(device, "pair");
        device.pair();
    }

    function cancelPair(device: var): void {
        if (!device)
            return;
        delete root.attempts[device.address];
        device.cancelPair();
    }

    function forget(device: var): void {
        if (!device)
            return;
        delete root.attempts[device.address];
        root.setFailure(device.address, "");
        device.forget();
    }

    // Discovery runs while at least one owner, such as an open drawer, asks.
    function scan(owner: string, on: bool): void {
        root.scanners = Lists.withOwner(root.scanners, owner, on);
    }

    function applyScan(): void {
        if (!root.available || !root.powered) {
            root.scanStarted = false;
        } else if (root.wantsScan && !root.adapter.discovering) {
            root.scanStarted = true;
            root.adapter.discovering = true;
        } else if (!root.wantsScan && root.scanStarted) {
            root.scanStarted = false;
            if (root.adapter.discovering)
                root.adapter.discovering = false;
        }
    }

    function settle(device: var): void {
        const action = root.attempts[device.address];
        if (action === "connect") {
            if (device.connected) {
                delete root.attempts[device.address];
            } else if (device.state === BluetoothLogic.Disconnected) {
                delete root.attempts[device.address];
                root.setFailure(device.address, "connect");
            }
        } else if (action === "pair" && !device.pairing) {
            delete root.attempts[device.address];
            if (device.paired) {
                device.trusted = true;
                root.connect(device);
            } else {
                root.setFailure(device.address, "pair");
            }
        }
    }

    Instantiator {
        model: Bluetooth.devices

        delegate: Connections {
            id: watcher

            required property var modelData

            target: modelData
            function onStateChanged(): void {
                root.settle(watcher.modelData);
            }
            function onPairingChanged(): void {
                root.settle(watcher.modelData);
            }
            function onPairedChanged(): void {
                root.settle(watcher.modelData);
            }
        }
    }

    Timer {
        id: failureExpiry
        interval: 8000
        onTriggered: root.failures = ({})
    }

    Connections {
        target: root.adapter
        function onDiscoveringChanged(): void {
            Qt.callLater(root.applyScan);
        }
    }
}
