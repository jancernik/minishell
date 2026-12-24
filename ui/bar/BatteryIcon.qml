pragma ComponentBehavior: Bound

import Quickshell.Services.UPower
import qs.services
import qs.theme
import "../../services/IndicatorLogic.js" as IndicatorLogic

// Battery status with optional percentage. Renders nothing on systems
// without a battery, even when enabled.
BarIcon {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool deviceCharging: {
        if (device === null)
            return false;
        return device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.PendingCharge;
    }
    readonly property bool liveHasBattery: {
        if (device === null || !device.ready || !device.isPresent)
            return false;
        return device.percentage > 0 || deviceCharging || device.state === UPowerDeviceState.Empty;
    }
    readonly property bool hasBattery: Mock.active ? Mock.batteryPresent : liveHasBattery
    readonly property bool liveCharging: hasBattery && (deviceCharging || !UPower.onBattery)
    readonly property bool charging: Mock.active ? Mock.batteryCharging : liveCharging
    readonly property var presentation: IndicatorLogic.battery(percent, charging, Theme.batteryLowThreshold)

    visible: Theme.batteryVisible && hasBattery
    name: presentation.icon
    dimmed: presentation.dimmed
    attention: presentation.low && Theme.batteryLowHighlight
    percent: {
        if (Mock.active)
            return Mock.batteryPercent;
        return hasBattery ? Math.round(device.percentage * 100) : 0;
    }
    hasPercent: true
    percentVisible: IndicatorLogic.batteryPercentVisible(Theme.batteryPercentage, presentation.low)
}
