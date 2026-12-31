import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.theme

// Closes a web panel from a click on another monitor, where its own surface gets no
// input. It lies above fullscreen windows and lets everything through meanwhile.
PanelWindow { // qmllint disable uncreatable-type
    id: root

    required property var modelData
    readonly property string monitorName: root.modelData?.name ?? ""
    readonly property int barEdge: HyprlandService.monitorCovered(root.monitorName) ? 0 : Theme.barHeight
    readonly property bool taking: WebPanels.current !== "" && WebPanels.monitor !== root.monitorName

    screen: modelData
    color: "transparent"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    // Known only from the interface, like the window's own type.
    margins.top: root.barEdge // qmllint disable missing-property
    WlrLayershell.namespace: "minishell-web-outside"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    // The window stays, because adding one delays the first frames of the panel.
    mask: Region {
        width: root.taking ? root.width : 0
        height: root.taking ? root.height : 0
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: WebPanels.hide()
    }
}
