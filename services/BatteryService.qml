pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "BatteryLogic.js" as BatteryLogic
import "Lists.js" as Lists

// The laptop battery and power profile for the battery drawer. Its charge
// history comes from UPower's GetHistory while a drawer watches, at most a
// week back.
Singleton {
    id: root

    readonly property var battery: {
        const isBattery = device => device.isLaptopBattery && device.isPresent;
        // The members of Quickshell's ObjectModel are invisible to qmllint 6.12,
        // which reports `values` as missing.
        return UPower.devices.values.find(isBattery) ?? null; // qmllint disable missing-property
    }
    readonly property bool present: battery !== null && battery.ready
    readonly property int percent: present ? Math.round(battery.percentage * 100) : 0
    readonly property int state: present ? battery.state : 0
    readonly property real timeToEmpty: present ? battery.timeToEmpty : 0
    readonly property real timeToFull: present ? battery.timeToFull : 0
    readonly property int health: present && battery.healthSupported ? Math.round(battery.healthPercentage) : -1
    readonly property bool runsOnBattery: UPower.onBattery
    readonly property int profile: PowerProfiles.profile
    readonly property bool hasPerformance: PowerProfiles.hasPerformanceProfile
    // Known history samples in time order: { t, v, state }.
    property var history: []
    property var watchers: []
    readonly property bool watched: watchers.length > 0
    readonly property string devicePath: present ? BatteryLogic.devicePath(battery.nativePath) : ""

    onWatchedChanged: {
        if (root.watched)
            root.readHistory();
    }
    onStateChanged: {
        if (root.watched)
            root.readHistory();
    }

    function watch(owner: string, on: bool): void {
        root.watchers = Lists.withOwner(root.watchers, owner, on);
    }

    function readHistory(): void {
        if (root.devicePath !== "")
            historyQuery.request();
    }

    function setProfile(profile: int): void {
        PowerProfiles.profile = profile;
    }

    ProbeProcess {
        id: historyQuery
        command: ["busctl", "--json=short", "call", "org.freedesktop.UPower", root.devicePath, "org.freedesktop.UPower.Device", "GetHistory", "suu", "charge", String(7 * 86400), "2000"]
        stdout: StdioCollector {
            onStreamFinished: root.history = BatteryLogic.samples(BatteryLogic.historyRows(text))
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.watched
        onTriggered: root.readHistory()
    }
}
