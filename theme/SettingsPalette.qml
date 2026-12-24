pragma Singleton

import QtQuick
import qs.theme

// Palette for the settings window. Text and control colors keep their
// defaults, so the window stays legible while the user edits the live
// palette. Card backgrounds and the icon font follow the live palette.
UiTokens {
    // Missing glyphs fall back to built-in drawings, so the live font is safe.
    iconFontFamily: UiPalette.iconFontFamily
    gradientEnabled: UiPalette.gradientEnabled
    restStart: UiPalette.restStart
    restEnd: UiPalette.restEnd
    hoverStart: UiPalette.hoverStart
    hoverEnd: UiPalette.hoverEnd
    selectedStart: UiPalette.selectedStart
    selectedEnd: UiPalette.selectedEnd
}
