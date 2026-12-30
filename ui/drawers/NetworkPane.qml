pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQml.Models
import qs.services
import qs.theme
import qs.ui.components
import "../../services/NetworkLogic.js" as NetworkLogic

// The network drawer: the Wi-Fi switch, the joined network, saved networks
// in range, wired and Tailscale, then other networks, which are shown and
// scanned for on request, and every saved profile. Opening other networks or
// its search button asks for a rescan, and the title reads Searching until
// NetworkManager has the results. Without a Wi-Fi adapter the header reads Wired.
// Networks are ranked strongest first while a scan brings them in; once it
// goes quiet the order holds and later networks join at the end, so rows do
// not shuffle as signals change. A saved or open network joins on click and
// a saved one's chevron shows Connect and Forget; a secured new one opens a
// password field. Addresses show in open rows.
UiDrawerPage {
    id: root

    // Set by the drawer while this pane is up.
    property bool active: false
    property string owner: "network-drawer"
    property var ranks: ({})
    // Ranks follow signal strength until a scan goes quiet.
    property bool settling: false
    property bool othersOpen: false
    property bool profilesOpen: false
    readonly property var wifiDevice: NetworkService.wifiDevice
    readonly property var wiredDevice: NetworkService.wiredDevice
    readonly property var networkMap: {
        const map = {};
        for (const network of NetworkService.networks)
            map["wifi:" + network.name] = network;
        return map;
    }
    readonly property var entries: NetworkLogic.listEntries({
        wifi: wifiDevice !== null,
        wifiOn: NetworkService.wifiOn,
        arranged: NetworkLogic.arrange(NetworkService.networks, ranks, NetworkService.joining),
        othersOpen: othersOpen,
        wired: wiredDevice !== null,
        wiredLink: wiredDevice?.hasLink ?? false,
        wiredConnected: wiredDevice?.connected ?? false,
        tailscale: NetworkService.tailscale !== null,
        profiles: NetworkLogic.profileOrder(NetworkService.profiles, NetworkService.networks),
        profilesOpen: profilesOpen
    })

    function address(device: var): string {
        return NetworkService.addresses[device?.name ?? ""] ?? "";
    }

    function settle(): void {
        root.settling = true;
        quiet.restart();
        settleLimit.restart();
        root.ranks = NetworkLogic.rank(NetworkService.networks, {});
    }

    onActiveChanged: {
        if (root.active) {
            root.settle();
        } else {
            openRows.clear();
            root.othersOpen = false;
            root.profilesOpen = false;
        }
        NetworkService.watch(root.owner, root.active);
    }
    onOthersOpenChanged: {
        if (root.othersOpen) {
            root.settle();
            NetworkService.search();
        }
        NetworkService.scan(root.owner, root.othersOpen && root.active);
    }
    Component.onDestruction: {
        NetworkService.watch(root.owner, false);
        NetworkService.scan(root.owner, false);
    }

    implicitWidth: 380
    maximumHeight: 720

    Connections {
        target: NetworkService
        function onNetworksChanged(): void {
            if (root.settling)
                quiet.restart();
            root.ranks = NetworkLogic.rank(NetworkService.networks, root.settling ? {} : root.ranks);
        }
    }

    Timer {
        id: quiet
        interval: 800
        onTriggered: root.settling = false
    }

    Timer {
        id: settleLimit
        interval: 3000
        onTriggered: root.settling = false
    }

    UiExclusiveGroup {
        id: openRows
    }

    Component {
        id: progress

        UiProgress {
            width: 44
            slim: true
            indeterminate: true
            label: "Connecting"
        }
    }

    header: UiSectionTitle {
        width: parent.width
        heading: true
        title: root.wifiDevice !== null ? "Wi-Fi" : "Wired"

        UiSwitch {
            id: wifiSwitch
            visible: root.wifiDevice !== null
            text: "Wi-Fi"
            enabled: NetworkService.wifiSwitchable
            onToggled: NetworkService.setWifiEnabled(checked)

            // A click flips the switch itself; NetworkManager decides.
            Binding {
                target: wifiSwitch
                property: "checked"
                value: NetworkService.wifiOn
            }
        }
    }

    // Two buttons under a row: an action and a quiet second one.
    component RowActions: Row {
        property alias primaryText: primaryButton.text
        property alias primaryVariant: primaryButton.variant
        property alias primaryAvailable: primaryButton.available
        property alias secondaryText: secondaryButton.text
        property alias secondaryVariant: secondaryButton.variant
        property alias secondaryVisible: secondaryButton.visible
        // The pointer or the keyboard focus is on the button.
        readonly property bool primaryHeld: primaryButton.hovered || primaryButton.visualFocus
        readonly property bool secondaryHeld: secondaryButton.hovered || secondaryButton.visualFocus

        signal primary
        signal secondary

        spacing: UiMetrics.gap

        UiButton {
            id: primaryButton
            onClicked: parent.primary()
        }
        UiButton {
            id: secondaryButton
            variant: "quiet"
            onClicked: parent.secondary()
        }
    }

    // An address inside an open row; nothing while it is unknown.
    component AddressText: UiText {
        property string address: ""
        property bool shown: true

        width: parent?.width ?? 0
        visible: shown && address !== ""
        variant: "detail"
        text: address
    }

    UiSectionList {
        id: list
        objectName: "network-list"
        width: parent.width
        entries: root.entries

        delegate: DelegateChooser {
            role: "kind"

            DelegateChoice {
                roleValue: "title"

                delegate: UiListSection {
                    id: sectionTitle

                    required property int index
                    required property string section
                    readonly property bool others: section === "other"

                    width: list.width
                    first: index === 0
                    title: {
                        if (section === "connected")
                            return "Connected";
                        if (section === "saved")
                            return "Available";
                        if (section === "profiles")
                            return "Saved networks";
                        return others ? "Other networks" : NetworkLogic.connectionsTitle(root.entries);
                    }
                    meta: others && NetworkService.searching ? "Searching" : ""
                    disclosure: others || section === "profiles"
                    expanded: others ? root.othersOpen : root.profilesOpen
                    onToggled: {
                        if (sectionTitle.others)
                            root.othersOpen = !root.othersOpen;
                        else
                            root.profilesOpen = !root.profilesOpen;
                    }

                    UiIconButton {
                        id: searchButton
                        visible: sectionTitle.others
                        Layout.preferredHeight: UiMetrics.sectionTitleHeight
                        compact: true
                        variant: "quiet"
                        checkable: true
                        iconName: "search"
                        accessibleLabel: "Search for networks"
                        onClicked: {
                            if (root.othersOpen)
                                NetworkService.search();
                            else
                                root.othersOpen = true;
                        }

                        // A click flips the button itself; the scan decides.
                        Binding {
                            target: searchButton
                            property: "checked"
                            value: NetworkService.searching
                        }
                    }
                }
            }

            DelegateChoice {
                roleValue: "wifi"

                delegate: UiDisclosureRow {
                    id: row

                    required property string key
                    required property string section
                    readonly property var network: root.networkMap[key] ?? null
                    readonly property bool joined: section === "connected"
                    readonly property bool unsaved: NetworkLogic.needsPassword(network, NetworkService.joining)
                    readonly property bool asksPassword: !joined && unsaved
                    readonly property string failure: NetworkService.failure(network)
                    readonly property bool working: NetworkLogic.busy(network)
                    readonly property bool cancellable: working && !joined
                    readonly property bool confirmingForget: forgetConfirm.pending !== ""
                    property real reveal: 1

                    function join(): void {
                        if (row.asksPassword && password.text !== "")
                            NetworkService.connectWithPassword(row.network, password.text);
                        else if (!row.asksPassword)
                            NetworkService.connect(row.network);
                    }

                    width: list.width
                    z: list.stacking(key, reveal)
                    enabled: network !== null
                    opacity: reveal
                    compact: !joined
                    group: openRows
                    expandable: joined || asksPassword || (network?.known ?? false)
                    headerToggles: joined
                    chevron: !joined && !asksPassword && expandable
                    title: String(network?.name ?? "")
                    iconName: NetworkLogic.signalIcon(network)
                    trailingIcon: section === "other" && failure !== "connect" && NetworkLogic.secured(network) ? "lock" : ""
                    trailing: {
                        if (failure === "connect")
                            return "Couldn't connect";
                        return section === "other" && !NetworkLogic.secured(network) ? "Open" : "";
                    }
                    trailingItem: working ? progress : null

                    onActivated: {
                        if (row.asksPassword)
                            row.toggle();
                        else
                            row.join();
                    }
                    onOpenChanged: {
                        forgetConfirm.clear();
                        if (row.open && row.asksPassword)
                            password.forceActiveFocus();
                        if (row.open)
                            return;
                        password.clear();
                        if (row.failure === "password")
                            NetworkService.setFailure(row.network.name, "");
                    }
                    onJoinedChanged: {
                        if (openRows.current === row)
                            openRows.clear();
                    }
                    onFailureChanged: {
                        if (row.failure === "password") {
                            openRows.select(row);
                            password.selectAll();
                            password.forceActiveFocus();
                        }
                    }
                    Component.onDestruction: {
                        if (openRows.current === row)
                            openRows.clear();
                    }

                    UiConfirm {
                        id: forgetConfirm
                        held: rowActions.secondaryHeld
                    }

                    AddressText {
                        shown: row.joined
                        address: root.address(root.wifiDevice)
                    }

                    UiField {
                        id: password
                        width: parent.width
                        visible: row.asksPassword
                        password: true
                        placeholderText: "Password"
                        errorText: row.failure === "password" ? "Wrong password" : ""
                        enabled: !row.working
                        Accessible.name: "Password for " + row.title
                        onAccepted: row.join()
                        onTextEdited: {
                            if (row.failure === "password")
                                NetworkService.setFailure(row.network.name, "");
                        }
                    }

                    RowActions {
                        id: rowActions
                        primaryText: row.joined ? "Disconnect" : "Connect"
                        primaryVariant: row.asksPassword ? "primary" : "normal"
                        primaryAvailable: !row.working && (!row.asksPassword || password.text !== "")
                        secondaryText: {
                            if (row.asksPassword || row.cancellable)
                                return "Cancel";
                            return row.confirmingForget ? "Forget network" : "Forget";
                        }
                        secondaryVariant: row.confirmingForget ? "danger" : "quiet"
                        onPrimary: {
                            if (row.joined)
                                NetworkService.disconnect(row.network);
                            else
                                row.join();
                        }
                        onSecondary: {
                            if (row.cancellable || row.asksPassword) {
                                NetworkService.cancel(row.network);
                                openRows.clear();
                            } else if (forgetConfirm.ask("forget")) {
                                openRows.clear();
                                NetworkService.forget(row.network);
                            }
                        }
                    }
                }
            }

            DelegateChoice {
                roleValue: "profile"

                delegate: UiDisclosureRow {
                    id: profileRow

                    required property string key
                    readonly property var profile: NetworkService.profiles.find(item => "profile:" + item.uuid === key) ?? null
                    readonly property var network: root.networkMap["wifi:" + (profile?.name ?? "")] ?? null
                    readonly property bool joined: NetworkLogic.linked(network)
                    readonly property bool joinable: network !== null && !joined
                    readonly property bool confirmingForget: profileConfirm.pending !== ""
                    property real reveal: 1

                    width: list.width
                    z: list.stacking(key, reveal)
                    enabled: profile !== null
                    opacity: reveal
                    compact: true
                    group: openRows
                    headerToggles: !joinable
                    chevron: true
                    title: String(profile?.name ?? "")
                    iconName: network !== null ? NetworkLogic.signalIcon(network) : "wifi-disconnected"
                    trailing: {
                        if (joined)
                            return "Connected";
                        return network === null ? "Not in range" : "";
                    }
                    trailingItem: NetworkLogic.busy(network) ? progress : null

                    onActivated: {
                        if (profileRow.joinable)
                            NetworkService.connect(profileRow.network);
                    }
                    onOpenChanged: profileConfirm.clear()
                    Component.onDestruction: {
                        if (openRows.current === profileRow)
                            openRows.clear();
                    }

                    UiConfirm {
                        id: profileConfirm
                        held: profileActions.primaryHeld
                    }

                    RowActions {
                        id: profileActions
                        primaryText: profileRow.confirmingForget ? "Forget network" : "Forget"
                        primaryVariant: profileRow.confirmingForget ? "danger" : "normal"
                        secondaryVisible: false
                        onPrimary: {
                            if (profileConfirm.ask("forget")) {
                                openRows.clear();
                                NetworkService.forgetProfile(profileRow.profile.uuid);
                            }
                        }
                    }
                }
            }

            DelegateChoice {
                roleValue: "hidden"

                delegate: UiDisclosureRow {
                    id: hiddenRow

                    required property string key
                    property real reveal: 1

                    function join(): void {
                        NetworkService.connectHidden(ssid.text.trim(), hiddenPassword.text);
                    }

                    width: list.width
                    z: list.stacking(key, reveal)
                    opacity: reveal
                    compact: true
                    group: openRows
                    title: "Hidden network…"
                    iconName: "plus"
                    trailingItem: NetworkService.hiddenJoining ? progress : null

                    onOpenChanged: {
                        if (hiddenRow.open) {
                            ssid.forceActiveFocus();
                        } else {
                            ssid.clear();
                            hiddenPassword.clear();
                            NetworkService.hiddenFailure = "";
                        }
                    }
                    Component.onDestruction: {
                        if (openRows.current === hiddenRow)
                            openRows.clear();
                    }

                    Connections {
                        target: NetworkService
                        function onHiddenJoiningChanged(): void {
                            const done = !NetworkService.hiddenJoining && NetworkService.hiddenFailure === "";
                            if (done && openRows.current === hiddenRow)
                                openRows.clear();
                        }
                    }

                    UiField {
                        id: ssid
                        width: parent.width
                        placeholderText: "Network name"
                        enabled: !NetworkService.hiddenJoining
                        errorText: NetworkService.hiddenFailure === "connect" ? "Couldn't connect" : ""
                        Accessible.name: "Hidden network name"
                        onAccepted: hiddenPassword.forceActiveFocus()
                        onTextEdited: NetworkService.hiddenFailure = ""
                    }
                    UiField {
                        id: hiddenPassword
                        width: parent.width
                        password: true
                        placeholderText: "Password"
                        enabled: !NetworkService.hiddenJoining
                        errorText: NetworkService.hiddenFailure === "password" ? "Wrong password" : ""
                        Accessible.name: "Hidden network password"
                        onAccepted: hiddenRow.join()
                        onTextEdited: NetworkService.hiddenFailure = ""
                    }
                    RowActions {
                        primaryText: "Connect"
                        primaryVariant: "primary"
                        primaryAvailable: ssid.text.trim() !== "" && !NetworkService.hiddenJoining
                        secondaryText: "Cancel"
                        onPrimary: hiddenRow.join()
                        onSecondary: {
                            NetworkService.cancelHidden();
                            openRows.clear();
                        }
                    }
                }
            }

            DelegateChoice {
                roleValue: "wired"

                delegate: UiDisclosureRow {
                    id: wiredRow

                    required property string key
                    readonly property bool connected: root.wiredDevice?.connected ?? false
                    property real reveal: 1

                    width: list.width
                    z: list.stacking(key, reveal)
                    opacity: reveal
                    group: openRows
                    title: "Ethernet"
                    detail: NetworkLogic.wiredDetail(connected, root.wiredDevice?.linkSpeed ?? 0)
                    iconName: "wired"

                    Component.onDestruction: {
                        if (openRows.current === wiredRow)
                            openRows.clear();
                    }

                    AddressText {
                        shown: wiredRow.connected
                        address: root.address(root.wiredDevice)
                    }

                    RowActions {
                        primaryText: wiredRow.connected ? "Disconnect" : "Connect"
                        secondaryVisible: false
                        onPrimary: {
                            openRows.clear();
                            if (wiredRow.connected)
                                NetworkService.disconnectWired();
                            else
                                NetworkService.connectWired();
                        }
                    }
                }
            }

            DelegateChoice {
                roleValue: "tailscale"

                delegate: UiDisclosureRow {
                    id: tailscaleRow

                    required property string key
                    readonly property bool running: NetworkService.tailscale?.running ?? false
                    readonly property string tailscaleAddress: NetworkService.tailscale?.address ?? ""
                    property real reveal: 1

                    width: list.width
                    z: list.stacking(key, reveal)
                    opacity: reveal
                    group: openRows
                    expandable: running && tailscaleAddress !== ""
                    title: "Tailscale"
                    detail: running ? "Connected" : "Stopped"
                    iconName: "vpn"

                    Component.onDestruction: {
                        if (openRows.current === tailscaleRow)
                            openRows.clear();
                    }

                    AddressText {
                        address: tailscaleRow.tailscaleAddress
                    }

                    RowActions {
                        primaryText: "Copy address"
                        secondaryVisible: false
                        onPrimary: {
                            NetworkService.copy(tailscaleRow.tailscaleAddress);
                            openRows.clear();
                        }
                    }
                }
            }
        }
    }
}
