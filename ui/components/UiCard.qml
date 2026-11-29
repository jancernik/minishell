pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// Groups rows on one tonal surface. Children stack vertically and a divider
// is drawn above every visible child after the first. Children set their own
// width, usually `parent.width`.
Item {
    id: root

    property UiTokens tokens: UiPalette
    default property alias content: column.data

    // Rows only: a Repeater among the content is a visible child without height.
    readonly property var rows: column.visibleChildren.filter(child => child.height > 0)

    implicitWidth: 280
    implicitHeight: column.implicitHeight

    UiTonalFill {
        anchors.fill: parent
        tokens: root.tokens
        radius: UiMetrics.cardRadius
    }

    Column {
        id: column
        width: parent.width

        // Siblings shown, hidden or added slide into place.
        move: Transition {
            enabled: UiMetrics.animate

            UiNumberMotion {
                properties: "y"
                duration: UiMetrics.layoutDuration
            }
        }
    }

    Repeater {
        model: Math.max(0, root.rows.length - 1)

        delegate: Rectangle {
            required property int index
            objectName: "card-divider"
            y: root.rows[index + 1]?.y ?? 0
            width: root.width
            height: 1
            color: root.tokens.line
            opacity: 0.45
        }
    }
}
