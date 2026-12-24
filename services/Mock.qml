pragma Singleton

import Quickshell
import qs.services

// Mocked status values for the bar icons. Only effective in debug builds
// (MINISHELL_DEBUG=1) with the debug.mock setting enabled; every consumer
// falls back to live system state otherwise.
Singleton {
    id: root

    readonly property bool active: Config.debugMode && Config.boolValue("debug.mock", false)

    readonly property string bt: Config.stringValue("debug.bt", "auto")
    readonly property string net: Config.stringValue("debug.net", "auto")
    readonly property int netStrength: Config.intValue("debug.netStrength", 70)
    readonly property int volume: Config.intValue("debug.volume", 50)
    readonly property bool volumeMuted: Config.boolValue("debug.volumeMuted", false)
    readonly property int micVolume: Config.intValue("debug.micVolume", 80)
    readonly property bool micMuted: Config.boolValue("debug.micMuted", false)
    readonly property bool batteryPresent: Config.boolValue("debug.batteryPresent", true)
    readonly property int batteryPercent: Config.intValue("debug.batteryPercent", 72)
    readonly property bool batteryCharging: Config.boolValue("debug.batteryCharging", false)
}
