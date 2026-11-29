pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.theme

// The shared scroll bar style. Callers set its parent, anchors and visibility.
Controls.ScrollBar {
    id: root

    property UiTokens tokens: UiPalette

    width: 8
    padding: 0
    policy: Controls.ScrollBar.AsNeeded
    active: visible
    background: Item {}
    // Replacing the style's handle drops its own hiding, so it is hidden here
    // while the content fits.
    contentItem: Rectangle {
        implicitWidth: 8
        radius: 4
        color: root.tokens.rail
        visible: root.size < 1 && root.policy !== Controls.ScrollBar.AlwaysOff
    }
}
