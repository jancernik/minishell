pragma Singleton

import QtQuick

// Stand-in for theme/SettingsPalette.qml. Its colors differ from UiPalette, so
// tests can tell which palette a control reads.
UiTokens {
    surface: "#090909"
    foreground: "#eeeeee"
    muted: "#bbbbbb"
    raised: "#1a1a1a"
    hover: "#2a2a2a"
}
