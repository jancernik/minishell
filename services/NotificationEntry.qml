import QtQuick
import Quickshell.Services.Notifications
import "NotificationLogic.js" as NotificationLogic

// One notification in the center: live while its sender's notification is
// tracked, or restored from history with the stored values only.
QtObject {
    id: root

    required property string key
    property Notification notification: null
    property int serverId: 0
    property int processId: 0
    property real time: Date.now()
    // In the popup stack, not only in the center.
    property bool popup: false
    // Popup lifetime in milliseconds; 0 waits for the user.
    property int popupTimeout: 0
    property bool popupPaused: false
    // Shown in the center, or there since before a restart.
    property bool seen: false
    // An unsent reply, shared by the cards that show this notification.
    property string replyDraft: ""
    // The user is typing that reply.
    property bool replying: false

    property string storedAppName: ""
    property string storedAppIcon: ""
    property string storedDesktopEntry: ""
    property string storedOrigin: ""
    property string storedSummary: ""
    property string storedBody: ""
    property int storedUrgency: NotificationLogic.Normal
    property string storedImage: ""

    readonly property bool live: notification !== null
    readonly property string appName: notification?.appName ?? storedAppName
    readonly property string appIcon: notification?.appIcon ?? storedAppIcon
    readonly property string desktopEntry: notification?.desktopEntry ?? storedDesktopEntry
    readonly property string summary: notification?.summary ?? storedSummary
    // Raw body markup; `styledBody` is safe to display.
    readonly property string body: notification?.body ?? storedBody
    readonly property var bodyParts: NotificationLogic.splitOrigin(body)
    // The sending site, which browsers keep out of the body when the server
    // advertises the hint.
    readonly property string originHint: notification ? String(notification.hints["x-kde-origin-name"] ?? "") : storedOrigin
    readonly property string origin: originHint || bodyParts.origin
    readonly property string styledBody: NotificationLogic.sanitizeBody(bodyParts.body)
    readonly property int urgency: notification?.urgency ?? storedUrgency
    readonly property string image: notification?.image ?? storedImage
    readonly property bool isTransient: notification?.transient ?? false
    readonly property int progress: NotificationLogic.progress(notification?.hints)
    readonly property var allActions: notification?.actions ?? [] // qmllint disable unresolved-type
    // Actions without "default", which clicking the notification invokes.
    readonly property var actions: allActions.filter(action => action.identifier !== "default")
    readonly property bool hasDefaultAction: allActions.some(action => action.identifier === "default")
    readonly property bool hasActionIcons: notification?.hasActionIcons ?? false
    readonly property bool hasInlineReply: notification?.hasInlineReply ?? false
    readonly property string inlineReplyPlaceholder: notification?.inlineReplyPlaceholder ?? ""

    // The sender changed the notification in place.
    signal replaced
    // The notification closed, for any reason.
    signal ended

    property Connections _updates: Connections {
        target: root.notification

        function onSummaryChanged(): void {
            root._replace();
        }
        function onBodyChanged(): void {
            root._replace();
        }
        function onHintsChanged(): void {
            root._replace();
        }
        function onImageChanged(): void {
            root._replace();
        }
        function onActionsChanged(): void {
            root._replace();
        }
        function onClosed(): void {
            root.ended();
        }
    }

    property bool _replacing: false

    function _replace(): void {
        if (root._replacing)
            return;
        root._replacing = true;
        Qt.callLater(() => {
            root._replacing = false;
            root.replaced();
        });
    }

    property Timer _popupTimer: Timer {
        interval: Math.max(1, root.popupTimeout)
        running: root.popup && root.popupTimeout > 0 && !root.popupPaused
        onTriggered: root.popupExpired()
    }

    signal popupExpired

    // Restarts the popup lifetime.
    function renewPopup(): void {
        if (root._popupTimer.running)
            root._popupTimer.restart();
    }
}
