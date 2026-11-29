pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// A section title inside a UiSectionList. Sections after the first sit
// further from the rows above them. Child items go after the meta text.
Item {
    id: root

    property UiTokens tokens: UiPalette
    property alias title: label.title
    property alias meta: label.meta
    property alias disclosure: label.disclosure
    property alias expanded: label.expanded

    signal toggled
    property bool first: false
    property bool dimmed: false
    default property alias trailing: label.trailing
    // Animated by the list as the title comes and goes.
    property real reveal: 1
    // Changes with the list's own layout, which slides the rows. An animated
    // gap would leave the rows below at stale places.
    readonly property real gap: first ? 0 : 16 - UiMetrics.rowGap

    implicitWidth: 280
    implicitHeight: label.implicitHeight + gap
    opacity: (dimmed ? UiMetrics.disabledOpacity : 1) * reveal

    UiSectionTitle {
        id: label
        y: root.gap
        width: parent.width
        tokens: root.tokens
        onToggled: root.toggled()
    }
}
