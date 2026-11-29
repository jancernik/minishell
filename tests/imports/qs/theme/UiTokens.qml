import QtQuick

// Stand-in for theme/UiTokens.qml without the Quickshell base type.
QtObject {
    property color surface: "#000000"
    property color foreground: "#f5f5f5"
    property color muted: "#c5c5c5"
    property color quiet: "#adadad"
    property color inverse: "#080808"
    property color action: "#f4f4f4"
    property color focus: "#ffffff"
    property color raised: "#161616"
    property color hover: "#292929"
    property color line: "#3e3e3e"
    property color rail: "#666666"
    property color danger: "#ffaaa5"
    property color dangerFill: "#322020"
    property color dangerHover: "#492a2a"
    property color attention: "#df9540"
    property color corner: "#000000"
    property color backdrop: "#000000"
    property bool gradientEnabled: true
    property color restStart: "#1d1d1d"
    property color restEnd: "#0d0d0d"
    property color hoverStart: "#282828"
    property color hoverEnd: "#111111"
    property color selectedStart: "#313131"
    property color selectedEnd: "#181818"
    property string iconFontFamily: "NotoSans Nerd Font Propo"

    function washStart(selected: bool, hovered: bool): color {
        return selected ? selectedStart : hovered ? hoverStart : restStart;
    }

    function washEnd(selected: bool, hovered: bool): color {
        return selected ? selectedEnd : hovered ? hoverEnd : restEnd;
    }
}
