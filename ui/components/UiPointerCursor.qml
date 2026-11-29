import QtQuick

// The pointing-hand cursor over an interactive control. Disabled controls
// keep the arrow. A covering MouseArea, even a disabled one, sets the cursor
// itself, so overlays that block input hide while they are not blocking.
HoverHandler {
    cursorShape: Qt.PointingHandCursor
}
