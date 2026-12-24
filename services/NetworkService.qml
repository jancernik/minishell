pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import "NetworkLogic.js" as NetworkLogic
import "Lists.js" as Lists

// Network devices and Wi-Fi networks for the network drawer, through
// NetworkManager. Joins that fail are remembered for a while, so rows can
// say so; a profile created by a failed password join is removed again.
// Addresses and Tailscale's state are read while a drawer watches. Without
// a scan, only networks with a profile and the joined one are listed.
// `profiles` lists every saved Wi-Fi profile, in range or not.
Singleton {
    id: root

    // The members of Quickshell's ObjectModel are invisible to qmllint 6.12,
    // which reports `values` as missing.
    readonly property var devices: Networking.devices.values // qmllint disable missing-property
    readonly property var wifiDevice: devices.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevice: devices.find(device => device.type === DeviceType.Wired) ?? null
    readonly property bool wifiOn: wifiDevice !== null && Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property bool wifiSwitchable: wifiDevice !== null && Networking.wifiHardwareEnabled
    readonly property var liveNetworks: wifiDevice?.networks.values ?? []
    // Replaced only when the networks change, so rows are not rebuilt.
    property var networks: []
    // Network name: "password" or "connect", for joins that just failed.
    property var failures: ({})
    // Network name: { password, known }, for joins in progress.
    property var attempts: ({})
    property var watchers: []
    readonly property bool watched: watchers.length > 0
    property var scanners: []
    readonly property bool scanning: scanners.length > 0
    // Interface name: IPv4 address.
    property var addresses: ({})
    // { running, address } while Tailscale is installed, else null.
    property var tailscale: null
    property string hiddenFailure: ""
    // Saved Wi-Fi profiles as { uuid, name }, read while a drawer watches.
    property var profiles: []
    // Profile UUIDs waiting for `nmcli connection delete`, the running one first.
    property var pendingDeletes: []
    // A rescan runs; it ends when NetworkManager has the results.
    readonly property bool searching: searchProcess.running
    readonly property int knownCount: networks.filter(network => network.known).length
    readonly property bool hiddenJoining: hiddenJoin.running

    onLiveNetworksChanged: {
        const next = liveNetworks ?? [];
        if (!Lists.same(root.networks, next))
            root.networks = next;
    }
    onWatchedChanged: {
        if (root.watched)
            root.refresh();
    }
    onKnownCountChanged: {
        if (root.watched)
            root.readProfiles();
    }
    onScanningChanged: {
        if (root.wifiDevice)
            root.wifiDevice.scannerEnabled = root.scanning;
    }
    onWifiDeviceChanged: {
        if (root.wifiDevice && root.scanning)
            root.wifiDevice.scannerEnabled = true;
    }

    // While at least one owner, such as an open drawer, watches, addresses
    // stay current.
    function watch(owner: string, on: bool): void {
        root.watchers = Lists.withOwner(root.watchers, owner, on);
    }

    // The Wi-Fi adapter scans while at least one owner asks.
    function scan(owner: string, on: bool): void {
        root.scanners = Lists.withOwner(root.scanners, owner, on);
    }

    function refresh(): void {
        addressQuery.request();
        tailscaleQuery.request();
        root.readProfiles();
    }

    function readProfiles(): void {
        profileQuery.request();
    }

    // Asks NetworkManager for a fresh scan now, without waiting for its own schedule.
    function search(): void {
        if (root.wifiOn && !searchProcess.running)
            searchProcess.running = true;
    }

    // Deletes run one at a time, in the order they were asked for.
    function forgetProfile(uuid: string): void {
        if (!/^[0-9a-fA-F-]{36}$/.test(uuid) || root.pendingDeletes.includes(uuid))
            return;
        root.pendingDeletes = root.pendingDeletes.concat([uuid]);
        root.deleteNextProfile();
    }

    function deleteNextProfile(): void {
        if (profileDelete.running || root.pendingDeletes.length === 0)
            return;
        profileDelete.command = ["nmcli", "connection", "delete", "uuid", root.pendingDeletes[0]];
        profileDelete.running = true;
    }

    function setWifiEnabled(on: bool): void {
        Networking.wifiEnabled = on;
    }

    function failure(network: var): string {
        return root.failures[network?.name ?? ""] ?? "";
    }

    function setFailure(name: string, kind: string): void {
        const next = Object.assign({}, root.failures);
        if (kind === "")
            delete next[name];
        else
            next[name] = kind;
        root.failures = next;
        if (kind !== "")
            failureExpiry.restart();
    }

    function begin(network: var, password: bool): void {
        root.attempts[network.name] = {
            password: password,
            known: network.known
        };
        root.setFailure(network.name, "");
    }

    function connect(network: var): void {
        if (!network || NetworkLogic.busy(network))
            return;
        root.begin(network, false);
        network.connect();
    }

    function connectWithPassword(network: var, password: string): void {
        if (!network || password === "")
            return;
        root.begin(network, true);
        network.connectWithPsk(password);
    }

    function disconnect(network: var): void {
        if (!network)
            return;
        delete root.attempts[network.name];
        network.disconnect();
    }

    function forget(network: var): void {
        if (!network)
            return;
        delete root.attempts[network.name];
        root.setFailure(network.name, "");
        network.forget();
    }

    function connectHidden(name: string, password: string): void {
        if (name === "" || hiddenJoin.running)
            return;
        root.hiddenFailure = "";
        const command = ["nmcli", "device", "wifi", "connect", name];
        if (password !== "")
            command.push("password", password);
        hiddenJoin.command = command.concat(["hidden", "yes"]);
        hiddenJoin.running = true;
    }

    function connectWired(): void {
        const network = root.wiredDevice?.network ?? null;
        if (network)
            network.connect();
        else if (root.wiredDevice)
            Quickshell.execDetached(["nmcli", "device", "connect", root.wiredDevice.name]);
    }

    function disconnectWired(): void {
        root.wiredDevice?.disconnect();
    }

    function copy(text: string): void {
        if (text !== "")
            Quickshell.execDetached(["wl-copy", "--", text]);
    }

    function settle(network: var, reason: int): void {
        const attempt = root.attempts[network.name];
        if (!attempt)
            return;
        if (reason >= 0) {
            delete root.attempts[network.name];
            const kind = NetworkLogic.failureKind(reason, attempt.password);
            root.setFailure(network.name, kind);
            // A failed password join leaves a profile with the wrong password.
            if (kind === "password" && !attempt.known && network.known)
                network.forget();
        } else if (network.connected) {
            delete root.attempts[network.name];
            root.refresh();
        }
    }

    Instantiator {
        model: root.wifiDevice?.networks ?? null

        delegate: Connections {
            id: watcher

            required property var modelData

            target: modelData
            function onConnectionFailed(reason: int): void {
                root.settle(watcher.modelData, reason);
            }
            function onConnectedChanged(): void {
                root.settle(watcher.modelData, -1);
            }
        }
    }

    Connections {
        target: root.wiredDevice
        function onConnectedChanged(): void {
            root.refresh();
        }
    }

    Timer {
        id: failureExpiry
        interval: 8000
        onTriggered: root.failures = ({})
    }

    // Tailscale's address can change while the drawer is open.
    Timer {
        interval: 10000
        repeat: true
        running: root.watched
        onTriggered: root.refresh()
    }

    ProbeProcess {
        id: addressQuery

        readonly property var shown: [root.wifiDevice, root.wiredDevice].filter(device => device !== null)
        readonly property var names: shown.map(device => device.name)

        command: ["sh", "-c", "for d in \"$@\"; do printf '%s\\t' \"$d\"; nmcli -g IP4.ADDRESS device show \"$d\" | head -n1; done", "sh"].concat(names)
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {};
                for (const line of text.split("\n")) {
                    const [name, address] = line.split("\t");
                    if (name)
                        next[name] = NetworkLogic.firstAddress(address);
                }
                root.addresses = next;
            }
        }
    }

    ProbeProcess {
        id: tailscaleQuery
        command: ["sh", "-c", "command -v tailscale >/dev/null && tailscale status --json"]
        stdout: StdioCollector {
            onStreamFinished: root.tailscale = NetworkLogic.tailscaleState(text)
        }
    }

    ProbeProcess {
        id: profileQuery

        readonly property string script: "ids=$(nmcli -t -f UUID,TYPE connection show | sed -n 's/:802-11-wireless$//p'); " + "[ -n \"$ids\" ] && nmcli -g connection.uuid,connection.id,802-11-wireless.ssid connection show $ids"

        command: ["sh", "-c", script]
        stdout: StdioCollector {
            onStreamFinished: {
                const next = NetworkLogic.wifiProfiles(text);
                if (JSON.stringify(next) !== JSON.stringify(root.profiles))
                    root.profiles = next;
            }
        }
    }

    Process {
        id: searchProcess
        command: ["nmcli", "-t", "-f", "SSID", "device", "wifi", "list", "--rescan", "yes"]
    }

    Process {
        id: profileDelete
    }

    // Driven by `running`, which also falls when nmcli fails to start.
    Connections {
        target: profileDelete
        function onRunningChanged(): void {
            if (profileDelete.running || root.pendingDeletes.length === 0)
                return;
            root.pendingDeletes = root.pendingDeletes.slice(1);
            root.readProfiles();
            Qt.callLater(root.deleteNextProfile);
        }
    }

    Process {
        id: hiddenJoin
        stderr: StdioCollector {
            id: hiddenErrors
        }
    }

    Connections {
        target: hiddenJoin
        function onExited(exitCode: int): void {
            if (exitCode !== 0)
                root.hiddenFailure = /secrets|password/i.test(hiddenErrors.text) ? "password" : "connect";
            root.refresh();
        }
    }
}
