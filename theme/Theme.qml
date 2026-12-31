pragma Singleton

import QtQuick
import Quickshell
import qs.services
import qs.theme

// Typed settings shared across the shell, and values derived from them such as barHeight.
Singleton {
    readonly property color foreground: UiPalette.foreground
    readonly property color attention: UiPalette.attention
    readonly property color corner: UiPalette.corner
    readonly property string iconFontFamily: UiPalette.iconFontFamily
    readonly property bool barSolid: Config.boolValue("bar.solidBackground", true)

    readonly property string fontFamily: Config.stringValue("ui.fontFamily", "Noto Nerd Font Propo")
    readonly property bool clockVisible: Config.boolValue("clock.show", true)
    readonly property bool notificationIndicator: Config.boolValue("notifications.indicator", true)
    readonly property string clockFormat: {
        const twelveHour = Config.stringValue("clock.format", "24-hour") === "12-hour";
        return twelveHour ? "hh:mm AP" : "hh:mm";
    }
    readonly property int clockFontSize: Config.intValue("clock.fontSize", 15)
    readonly property int clockFontWeight: Config.intValue("clock.fontWeight", 700)

    readonly property int workspacesPerMonitor: 5
    readonly property int workspaceDotSize: Config.intValue("workspaces.dotSize", 9)
    // At least 17 px, so smaller dots do not shrink the bar.
    readonly property int workspaceRowHeight: Math.max(workspaceDotSize, 17)
    readonly property int workspaceActiveWidth: Config.intValue("workspaces.activeWidth", 18)
    readonly property int workspaceGap: Config.intValue("workspaces.gap", 4)
    readonly property int workspacePaddingX: Config.intValue("workspaces.paddingX", 20)
    readonly property int workspacePaddingY: Config.intValue("workspaces.paddingY", 10)
    readonly property int workspaceTransitionDuration: Config.intValue("workspaces.transitionDuration", 150)
    readonly property int workspaceAttentionPulseDuration: Config.intValue("workspaces.attentionPulseDuration", 500)
    readonly property real workspaceOccupiedOpacity: Config.realValue("workspaces.occupiedOpacity", 0.6)
    readonly property real workspaceEmptyOpacity: Config.realValue("workspaces.emptyOpacity", 0.4)
    readonly property bool workspaceLivePreviews: Config.boolValue("workspaces.livePreviews", false)
    // The size of an empty workspace's dot next to an occupied one.
    readonly property real workspaceEmptyScale: 0.6

    readonly property int barHeight: {
        const workspaceHeight = workspacePaddingY * 2 + workspaceRowHeight;
        return Math.max(workspaceHeight, clockVisible ? clockFontSize + 12 : 0);
    }
    readonly property bool bluetoothVisible: Config.boolValue("indicators.bluetooth", true)
    readonly property bool networkVisible: Config.boolValue("indicators.network", true)
    readonly property bool volumeVisible: Config.boolValue("indicators.volume", true)
    readonly property bool microphoneVisible: Config.boolValue("indicators.microphone", false)
    readonly property bool volumePercentageVisible: Config.boolValue("indicators.volumePercentage", false)
    readonly property bool percentageOnHover: Config.boolValue("indicators.percentageOnHover", true)
    readonly property bool batteryVisible: Config.boolValue("battery.show", true)
    readonly property string batteryPercentage: Config.stringValue("battery.percentage", "low")
    readonly property int batteryLowThreshold: Config.intValue("battery.lowThreshold", 20)
    readonly property bool batteryLowHighlight: Config.boolValue("battery.lowHighlight", true)

    readonly property color liquidColor: UiPalette.surface
    readonly property color liquidBackdropColor: UiPalette.backdrop
    readonly property real liquidBackdropOpacity: Config.realValue("liquid.backdropOpacity", 0.38)
    readonly property bool liquidBackdropBlur: Config.boolValue("liquid.backdropBlur", false)
    readonly property int liquidBackdropBlurRadius: Config.intValue("liquid.backdropBlurRadius", 32)
    readonly property bool liquidBackdropCustomDuration: Config.boolValue("liquid.backdropCustomDuration", false)
    readonly property int liquidBackdropDuration: Config.intValue("liquid.backdropDuration", 450)
    readonly property int liquidMotionDuration: Config.intValue("liquid.motionDuration", 385)
    readonly property string osdScrollDirection: Config.stringValue("osd.scrollDirection", "bottom-to-top")
    // Used by the display outline, the corner masks and the bar's side-edge corners.
    readonly property int cornerRadius: Config.intValue("corners.radius", 15)

    // Radius of free surface corners.
    readonly property int surfaceRadius: Config.intValue("liquid.surfaceRadius", 24)

    // Radius of the joins between surfaces, and to the bar and screen edges.
    readonly property int morphRadius: Config.intValue("liquid.morphRadius", 32)
}
