pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Effects
import qs.theme

// A floating panel attached to `anchorItem`. It opens below the anchor with
// right edges aligned, flips above when there is no room below, and `margins`
// keeps it inside the window.
Controls.Popup {
    id: root

    property UiTokens tokens: UiPalette
    property Item anchorItem: null
    property real gap: 6
    // Placement is read when the popup opens or resizes, so an anchor that
    // moves while it is open keeps the side it opened on.
    readonly property bool flipped: visible && anchorItem !== null && fitsAboveOnly(height)

    function fitsAboveOnly(popupHeight: real): bool {
        const window = anchorItem?.Window.window ?? null;
        if (!window)
            return false;
        const top = anchorItem.mapToItem(null, 0, 0).y;
        const needed = popupHeight + gap;
        return top + anchorItem.height + needed > window.height - margins && top - needed >= margins;
    }

    parent: anchorItem
    x: anchorItem ? anchorItem.width - width : 0
    y: !anchorItem ? 0 : flipped ? -height - gap : anchorItem.height + gap
    margins: 8
    padding: 12
    focus: true
    // Pressing the anchor does not close the popover, so the anchor's own
    // click can toggle it.
    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent

    // Separated from what lies below by its shadow, without an outline.
    background: Item {
        RectangularShadow {
            anchors.fill: surface
            radius: surface.radius
            offset.y: 6
            blur: 24
            spread: 0
            color: Qt.rgba(0, 0, 0, 0.6)
        }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: UiMetrics.cardRadius
            color: root.tokens.raised
        }
    }
}
