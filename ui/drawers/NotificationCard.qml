import QtQuick
import Quickshell
import qs.services
import qs.ui.components
import "../../services/NotificationLogic.js" as NotificationLogic

// A notification entry of NotificationService as a card, with its actions. An
// unsent reply is kept with the entry, so every card of the notification shows
// it and it outlasts the popup.
UiNotificationCard {
    id: root

    required property string key
    // The entry with that key, or null once it is gone.
    property var current: null
    // The last one, so a card keeps its content while it fades out.
    property var entry: null
    property real now: Date.now()

    // A theme icon name, local path or local URL as a URL, or "". Remote
    // URLs are refused, so a notification cannot make the shell fetch them.
    function iconSource(icon: string): string {
        if (icon === "")
            return "";
        if (icon.startsWith("/"))
            return NotificationLogic.fileUrl(icon);
        if (/^(file|image|qrc):/.test(icon))
            return icon;
        if (/^[a-z][a-z0-9+.-]*:/i.test(icon))
            return "";
        return Quickshell.iconPath(icon, true);
    }

    // Quickshell turns an image-path icon name into an icon request, which
    // draws a placeholder for a missing icon; those show no image.
    function imageSource(image: string): string {
        const prefix = "image://icon/";
        return image.startsWith(prefix) ? root.iconSource(image.slice(prefix.length)) : image;
    }

    appName: entry?.appName ?? ""
    origin: entry?.origin ?? ""
    age: entry ? NotificationLogic.age(entry.time, root.now) : ""
    summary: entry?.summary ?? ""
    body: entry?.styledBody ?? ""
    image: root.imageSource(entry?.image ?? "")
    appIcon: root.iconSource(entry?.appIcon ?? "")
    critical: entry?.urgency === NotificationLogic.Critical
    actions: (entry?.actions ?? []).map(action => ({
                identifier: action.identifier,
                text: action.text,
                iconSource: entry.hasActionIcons ? Quickshell.iconPath(action.identifier, true) : ""
            }))
    progress: entry?.progress ?? -1
    hasReply: entry?.hasInlineReply ?? false
    replyPlaceholder: entry?.inlineReplyPlaceholder ?? ""
    onActivated: {
        if (root.entry)
            NotificationService.activate(root.entry);
    }
    onDismissed: {
        if (root.entry)
            NotificationService.dismiss(root.entry);
    }
    onActionInvoked: identifier => {
        if (root.entry)
            NotificationService.invoke(root.entry, identifier);
    }
    onReplied: text => {
        if (root.entry)
            NotificationService.reply(root.entry, text);
    }

    onCurrentChanged: {
        if (root.current)
            root.entry = root.current;
    }
    onReplyTextChanged: {
        if (root.entry)
            root.entry.replyDraft = root.replyText;
    }
    onReplyingChanged: {
        if (root.entry)
            root.entry.replying = root.replying;
    }
    Component.onCompleted: root.replyText = root.entry?.replyDraft ?? ""
    Component.onDestruction: {
        if (root.entry && root.replying)
            root.entry.replying = false;
    }
}
