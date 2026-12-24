pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// One view in a UiViewStack. Its children stack in a column. While another
// page is current, it fades out and takes no pointer input, but keeps its
// look, so controls never flash a disabled state during the fade.
Item {
    id: root

    readonly property bool current: (parent?.parent as UiViewStack)?.currentPage === root
    property real spacing: UiMetrics.gap
    default property alias content: column.data

    width: parent?.width ?? 0
    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight
    opacity: current ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        enabled: UiMetrics.animate

        UiNumberMotion {}
    }

    Column {
        id: column
        width: parent.width
        spacing: root.spacing
    }

    // Hidden while current: a disabled MouseArea would still set the cursor.
    MouseArea {
        objectName: "stack-page-shield"
        anchors.fill: parent
        z: 1
        visible: !root.current
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        preventStealing: true
        onWheel: wheel => wheel.accepted = true
    }
}
