pragma Singleton

import QtQuick
import qs.services
import qs.theme

// Palette bound to the [palette] config table.
UiTokens {
    surface: Config.stringValue("palette.surface", "#000000")
    foreground: Config.stringValue("palette.foreground", "#f5f5f5")
    muted: Config.stringValue("palette.muted", "#c5c5c5")
    quiet: Config.stringValue("palette.quiet", "#adadad")
    inverse: Config.stringValue("palette.inverse", "#080808")
    action: Config.stringValue("palette.action", "#f4f4f4")
    focus: Config.stringValue("palette.focus", "#ffffff")
    raised: Config.stringValue("palette.raised", "#161616")
    hover: Config.stringValue("palette.hover", "#292929")
    line: Config.stringValue("palette.line", "#3e3e3e")
    rail: Config.stringValue("palette.rail", "#666666")
    danger: Config.stringValue("palette.danger", "#ffaaa5")
    dangerFill: Config.stringValue("palette.dangerFill", "#322020")
    dangerHover: Config.stringValue("palette.dangerHover", "#492a2a")
    attention: Config.stringValue("palette.attention", "#df9540")
    corner: Config.stringValue("palette.corner", "#000000")
    backdrop: Config.stringValue("palette.backdrop", "#000000")
    gradientEnabled: Config.boolValue("palette.wash.gradientEnabled", true)
    restStart: Config.stringValue("palette.wash.restStart", "#1d1d1d")
    restEnd: Config.stringValue("palette.wash.restEnd", "#0d0d0d")
    hoverStart: Config.stringValue("palette.wash.hoverStart", "#282828")
    hoverEnd: Config.stringValue("palette.wash.hoverEnd", "#111111")
    selectedStart: Config.stringValue("palette.wash.selectedStart", "#313131")
    selectedEnd: Config.stringValue("palette.wash.selectedEnd", "#181818")
    iconFontFamily: Config.stringValue("palette.iconFontFamily", "NotoSans Nerd Font Propo")
}
