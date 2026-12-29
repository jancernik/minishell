import QtQuick
import qs.liquid
import qs.services
import "../../services/NotificationLogic.js" as NotificationLogic

// Critical popups on a monitor covered by a fullscreen window, at the top
// center of the screen. NotificationDrawer shows them everywhere else.
LiquidDrawerGroup {
    id: root

    property string monitorName: ""
    readonly property bool covered: HyprlandService.monitorCovered(root.monitorName)
    readonly property var alerts: {
        if (!root.covered || NotificationService.popupMonitor !== root.monitorName)
            return [];
        return NotificationService.popups.filter(entry => entry.urgency === NotificationLogic.Critical);
    }
    readonly property bool holdsPopups: root.alerts.length > 0 && (root.pointerInside || root.typing)
    readonly property string holder: presentationId + "@" + monitorName

    presentationId: "shell-notification-alerts"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignHCenter
    open: popups.ready
    selectedPaneId: "popups"

    onClosed: popups.forget()
    onHoldsPopupsChanged: NotificationService.holdPopups(root.holder, root.holdsPopups)
    Component.onDestruction: NotificationService.holdPopups(root.holder, false)

    Shortcut {
        sequence: "Escape"
        enabled: root.typing
        onActivated: root.releaseKeyboard()
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.presented
        onTriggered: popups.now = Date.now()
    }

    NotificationPopups {
        id: popups
        entries: root.alerts
    }
}
