pragma ComponentBehavior: Bound

import Quickshell.Bluetooth
import qs.services
import qs.theme
import "../../services/IndicatorLogic.js" as IndicatorLogic

// Bluetooth adapter status. Off when there is no adapter or it is disabled.
BarIcon {
    id: root

    // Quickshell's type information names this property's type without its
    // namespace, so qmllint cannot resolve it.
    readonly property var adapter: Bluetooth.defaultAdapter // qmllint disable unresolved-type
    readonly property bool powered: adapter !== null && adapter.enabled
    readonly property bool discovering: powered && adapter.discovering
    // The members of Quickshell's ObjectModel are invisible to qmllint 6.12,
    // which reports `values` as missing.
    readonly property var devices: Bluetooth.devices.values // qmllint disable missing-property
    readonly property bool connected: powered && devices.some(device => device.connected)

    // Live adapter state in the mock's vocabulary, so mocking swaps one value.
    readonly property string liveState: {
        if (!powered)
            return "off";
        if (connected)
            return "connected";
        return discovering ? "discovering" : "idle";
    }
    readonly property string adapterState: Mock.active && Mock.bt !== "auto" ? Mock.bt : liveState
    readonly property var presentation: IndicatorLogic.bluetooth(adapterState)

    visible: Theme.bluetoothVisible
    name: presentation.icon
    dimmed: presentation.dimmed
}
