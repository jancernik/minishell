pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Networking
import qs.services
import qs.theme
import "../../services/IndicatorLogic.js" as IndicatorLogic

// Network status. A connected wired device wins over Wi-Fi.
BarIcon {
    id: root

    // The members of Quickshell's ObjectModel are invisible to qmllint 6.12,
    // which reports `values` as missing.
    readonly property var devices: Networking.devices.values // qmllint disable missing-property
    readonly property var wifiDevice: devices.find(device => device.type === DeviceType.Wifi) ?? null
    readonly property bool wiredConnected: {
        const isWiredLink = device => device.type === DeviceType.Wired && device.connected;
        return root.devices.some(isWiredLink);
    }
    readonly property bool wifiEnabled: wifiDevice !== null && Networking.wifiEnabled && Networking.wifiHardwareEnabled
    readonly property var activeWifi: wifiDevice?.networks.values.find(network => network.connected) ?? null

    // Live state in the mock's vocabulary, so mocking swaps one value.
    readonly property string liveState: {
        if (wiredConnected)
            return "wired";
        if (!wifiEnabled)
            return "off";
        return activeWifi !== null ? "wifi" : "none";
    }
    // Quickshell normalizes signal strength to 0..1.
    readonly property int liveStrength: activeWifi !== null ? Math.round(activeWifi.signalStrength * 100) : -1
    readonly property bool mocked: Mock.active && Mock.net !== "auto"
    readonly property string netState: mocked ? Mock.net : liveState
    readonly property int strength: mocked ? Mock.netStrength : liveStrength
    readonly property var presentation: IndicatorLogic.network(netState, strength)
    // Switching Wi-Fi passes through several states within moments; the icon
    // shows the one it settles on. Switching off shows at once.
    property var shown: null

    onPresentationChanged: {
        const same = root.shown?.icon === presentation.icon && root.shown?.dimmed === presentation.dimmed;
        if (same || presentation.icon === "wifi-off" || !root.shown) {
            settle.stop();
            root.shown = presentation;
        } else {
            settle.restart();
        }
    }
    Component.onCompleted: root.shown = presentation

    visible: Theme.networkVisible
    name: shown?.icon ?? ""
    dimmed: shown?.dimmed ?? false

    Timer {
        id: settle
        interval: 600
        onTriggered: root.shown = root.presentation
    }
}
