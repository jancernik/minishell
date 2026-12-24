pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.services
import "NotificationLogic.js" as NotificationLogic

// The desktop notification server. Every notification lands in the center;
// new ones also pop up on the focused monitor, unless a fullscreen window
// covers it and the notification is not critical. A popup leaves the stack
// when its time runs out while the notification stays in the center until
// it is dismissed, acted on, or closed by its sender. The center survives
// restarts through a history file, without the actions the senders forgot.
// With the module turned off the server never starts, so another daemon can
// take the bus name. A started server holds the name until the shell exits,
// so turning the module off restarts the shell.
Singleton {
    id: root

    // Newest first.
    property var entries: []
    readonly property var popups: root.entries.filter(entry => entry.popup)
    // Some notification arrived since the center was last opened.
    readonly property bool unseen: root.entries.some(entry => !entry.seen)
    readonly property var groups: NotificationLogic.group(root.entries)
    // The monitor the popup stack shows on.
    property string popupMonitor: ""
    // Popups keep their time while the user is on them.
    property bool popupsPaused: false
    // The monitor whose center is open, where new notifications show
    // without popping up.
    property string centerMonitor: ""
    // The monitor whose fullscreen window a critical popup shows over, or "".
    property string overFullscreenMonitor: ""
    property bool historyLoaded: false

    readonly property int lowTimeout: Config.intValue("notifications.lowTimeout", 4) * 1000
    readonly property int normalTimeout: Config.intValue("notifications.normalTimeout", 6) * 1000
    readonly property int maxPopups: Math.max(1, Config.intValue("notifications.maxPopups", 3))
    readonly property int historyLimit: Math.max(0, Config.intValue("notifications.historyLimit", 100))
    readonly property bool enabled: Config.boolValue("notifications.enabled", true) && !Config.isolated
    property bool serverStarted: false
    readonly property bool sounds: Config.boolValue("notifications.sounds", true)
    readonly property string soundChoice: Config.stringValue("notifications.sound", "message")
    readonly property string criticalSoundChoice: Config.stringValue("notifications.criticalSound", "warning")
    readonly property string soundFile: {
        const path = Config.stringValue("notifications.soundFile", "").trim();
        return path.startsWith("~/") ? String(Quickshell.env("HOME")) + path.slice(1) : path;
    }
    readonly property string stateDirectory: {
        const xdg = String(Quickshell.env("XDG_STATE_HOME") ?? "");
        return (xdg.startsWith("/") ? xdg : String(Quickshell.env("HOME")) + "/.local/state") + "/minishell";
    }
    readonly property string historyPath: root.stateDirectory + "/notifications.json"
    property bool directoryReady: false

    // Clear all ran, from the center, IPC or a shortcut.
    signal cleared
    property var pendingPresents: []

    property real lastTime: 0

    // Strictly increasing, so notifications sent together keep their order.
    function nextTime(): real {
        root.lastTime = Math.max(Date.now(), root.lastTime + 1);
        return root.lastTime;
    }

    // Referenced once at startup so the server takes the bus name.
    function initialize(): void {
    }

    function add(notification: Notification): void {
        notification.tracked = true;
        if (notification.lastGeneration) {
            const restored = root.keptEntry(notification.id);
            if (restored) {
                restored.notification = notification;
                if (restored.urgency === NotificationLogic.Critical)
                    root.present(restored);
                return;
            }
        }
        const entry = entryComponent.createObject(root, {
            key: `${Quickshell.processId}-${notification.id}-${Date.now()}`,
            notification: notification,
            serverId: notification.id,
            processId: Quickshell.processId,
            time: root.nextTime()
        }) as NotificationEntry;
        root.entries = [entry].concat(root.entries);
        if (notification.lastGeneration || root.centerMonitor !== "") {
            entry.seen = true;
        }
        if (!notification.lastGeneration) {
            root.present(entry);
            root.playSound(notification);
        }
        saveTimer.restart();
    }

    // The history entry of a notification this process kept over a reload.
    function keptEntry(serverId: int): var {
        const ours = entry => entry.processId === Quickshell.processId && entry.serverId === serverId;
        return root.entries.find(entry => !entry.live && ours(entry)) ?? null;
    }

    function restoreEntry(record: var): var {
        return entryComponent.createObject(root, {
            key: record.key,
            serverId: record.serverId,
            processId: record.processId,
            time: record.time,
            storedAppName: record.appName,
            storedAppIcon: record.appIcon,
            storedDesktopEntry: record.desktopEntry,
            storedOrigin: record.origin,
            storedSummary: record.summary,
            storedBody: record.body,
            storedUrgency: record.urgency,
            storedImage: record.image,
            seen: record.seen
        });
    }

    // Pops the entry up, or keeps it in the center behind a fullscreen
    // window. HyprlandService follows which monitors a fullscreen window
    // covers; while it is updating, the entry waits for the result.
    function present(entry: var): void {
        entry.time = root.nextTime();
        root.entries = root.entries.slice().sort((a, b) => b.time - a.time);
        saveTimer.restart();
        root.pendingPresents = root.pendingPresents.concat([
            {
                entry: entry,
                monitor: Hyprland.focusedMonitor?.name ?? ""
            }
        ]);
        root.finishPresents();
    }

    function finishPresents(): void {
        if (!HyprlandService.coverageKnown || root.pendingPresents.length === 0)
            return;
        const pending = root.pendingPresents;
        root.pendingPresents = [];
        for (const request of pending) {
            if (!root.entries.includes(request.entry))
                continue;
            if (!HyprlandService.monitorCovered(request.monitor))
                root.show(request.entry, request.monitor, false);
            else if (request.entry.urgency === NotificationLogic.Critical)
                root.show(request.entry, request.monitor, true);
            else
                root.retirePopup(request.entry);
        }
    }

    // A transient notification pops up even under an open center, so it
    // still expires.
    function show(entry: var, monitorName: string, overFullscreen: bool): void {
        if (!entry.isTransient && monitorName !== "" && monitorName === root.centerMonitor)
            return;
        root.popupMonitor = monitorName;
        root.overFullscreenMonitor = overFullscreen ? monitorName : "";
        entry.popupTimeout = NotificationLogic.popupTimeout(entry.urgency, entry.notification?.expireTimeout ?? -1, {
            low: root.lowTimeout,
            normal: root.normalTimeout
        });
        entry.popup = true;
        entry.renewPopup();
        const shown = root.entries.filter(candidate => candidate.popup);
        for (const extra of shown.slice(root.maxPopups))
            root.retirePopup(extra);
    }

    // The user has seen them all, for example in the center.
    function retirePopups(): void {
        for (const entry of root.popups)
            root.retirePopup(entry);
    }

    // Transient notifications skip the center, so leaving the stack expires
    // them.
    function retirePopup(entry: var): void {
        if (entry.isTransient && entry.live)
            entry.notification.expire();
        else
            entry.popup = false;
    }

    function remove(entry: var): void {
        if (!root.entries.includes(entry))
            return;
        root.snapshot(entry);
        entry.popup = false;
        root.entries = root.entries.filter(candidate => candidate !== entry);
        saveTimer.restart();
        // Views may still be animating it out.
        entry.destroy(2000);
    }

    // Keeps a live entry's values for views that outlast its notification.
    function snapshot(entry: var): void {
        if (!entry.live)
            return;
        entry.storedAppName = entry.appName;
        entry.storedAppIcon = entry.appIcon;
        entry.storedDesktopEntry = entry.desktopEntry;
        entry.storedOrigin = entry.origin;
        entry.storedSummary = entry.summary;
        entry.storedBody = entry.body;
        entry.storedUrgency = entry.urgency;
        entry.storedImage = entry.image;
    }

    function markSeen(): void {
        for (const entry of root.entries)
            entry.seen = true;
        saveTimer.restart();
    }

    function liveEntry(serverId: int): var {
        return root.entries.find(entry => entry.live && entry.serverId === serverId) ?? null;
    }

    function dismiss(entry: var): void {
        if (entry.live)
            entry.notification.dismiss();
        else
            root.remove(entry);
    }

    function clear(): void {
        for (const entry of root.entries.slice())
            root.dismiss(entry);
        root.cleared();
    }

    function clearGroup(key: string): void {
        for (const entry of root.entries.filter(candidate => NotificationLogic.appKey(candidate) === key))
            root.dismiss(entry);
    }

    function invoke(entry: var, identifier: string): void {
        const action = entry.allActions.find(candidate => candidate.identifier === identifier);
        if (!action)
            return;
        const desktopEntry = entry.desktopEntry;
        const appName = entry.appName;
        action.invoke();
        root.focusApp(desktopEntry, appName);
    }

    // Clicking a notification runs its default action. Without one, it
    // focuses the app and dismisses the notification.
    function activate(entry: var): void {
        if (entry.hasDefaultAction) {
            root.invoke(entry, "default");
            return;
        }
        root.focusApp(entry.desktopEntry, entry.appName);
        root.dismiss(entry);
    }

    function reply(entry: var, text: string): void {
        if (entry.live && entry.hasInlineReply && text !== "")
            entry.notification.sendInlineReply(text);
    }

    // Quickshell sends no activation token, so the sender's window is
    // focused through Hyprland.
    function focusApp(desktopEntry: string, appName: string): void {
        focusProbe.names = [desktopEntry, appName];
        if (!focusProbe.names.every(name => !name))
            focusProbe.running = true;
    }

    // The app's own sound, else the configured one for its urgency.
    function playSound(notification: Notification): void {
        if (!root.sounds)
            return;
        const critical = notification.urgency === NotificationLogic.Critical;
        const choice = critical && root.criticalSoundChoice !== "same" ? root.criticalSoundChoice : root.soundChoice;
        const fallback = NotificationLogic.settingSound(choice, root.soundFile);
        const command = NotificationLogic.soundCommand(notification.hints, fallback);
        if (command)
            Quickshell.execDetached(command);
    }

    // Restarts the shell once the setting that turned the module off is saved,
    // so the restarted shell reads it.
    function restartShell(): void {
        Quickshell.execDetached([Quickshell.shellDir + "/run.sh", "--restart"]);
    }

    // Icons and images saved as files, such as a browser's temporary site
    // icons, are checked first, so a missing one never reaches a card.
    function loadHistory(text: string): void {
        const records = NotificationLogic.restore(text);
        const files = NotificationLogic.recordFiles(records);
        if (files.length === 0) {
            root.finishHistory(records);
            return;
        }
        fileCheck.records = records;
        fileCheck.command = ["sh", "-c", 'for f; do [ -r "$f" ] && printf "%s\\n" "$f"; done; exit 0', "sh"].concat(files);
        fileCheck.running = true;
    }

    function finishHistory(records: var): void {
        const restored = records.map(record => root.restoreEntry(record));
        root.entries = root.entries.concat(restored).sort((a, b) => b.time - a.time);
        root.historyLoaded = true;
    }

    Component {
        id: entryComponent

        NotificationEntry {
            id: entry

            popupPaused: root.popupsPaused
            onReplaced: root.present(entry)
            onPopupExpired: root.retirePopup(entry)
            // Dismissed, acted on, expired, or recalled by the sender.
            onEnded: root.remove(entry)
        }
    }

    Timer {
        id: saveTimer

        interval: 500
        onTriggered: {
            if (root.historyLoaded && root.directoryReady)
                historyFile.setText(JSON.stringify(NotificationLogic.serialize(root.entries, root.historyLimit)));
        }
    }

    Process {
        id: ensureDirectory

        command: ["mkdir", "-p", root.stateDirectory]
        running: true
    }

    Connections {
        target: ensureDirectory

        function onExited(): void {
            root.directoryReady = true;
        }
    }

    FileView {
        id: historyFile

        path: root.directoryReady ? root.historyPath : ""
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (!root.historyLoaded)
                root.loadHistory(text());
        }
        onLoadFailed: {
            if (!root.historyLoaded)
                root.loadHistory("[]");
        }
    }

    // Started after the history loads, so notifications kept over a reload
    // find their entries.
    LazyLoader {
        active: root.historyLoaded && root.enabled
        onActiveChanged: {
            if (active)
                root.serverStarted = true;
        }

        NotificationServer {
            keepOnReload: true
            persistenceSupported: true
            bodySupported: true
            bodyMarkupSupported: true
            bodyHyperlinksSupported: true
            bodyImagesSupported: true
            actionsSupported: true
            actionIconsSupported: true
            imageSupported: true
            inlineReplySupported: true
            extraHints: ["sound", "x-kde-origin-name"]
            onNotification: notification => root.add(notification)
        }
    }

    // Output arrives with `running` already false. A check that fails to
    // start reports only `running`, and the history then loads unchecked.
    Process {
        id: fileCheck

        property var records: null

        function settle(existing: var): void {
            const records = fileCheck.records;
            if (records === null)
                return;
            fileCheck.records = null;
            root.finishHistory(existing === null ? records : NotificationLogic.withoutMissingFiles(records, existing));
        }

        stdout: StdioCollector {
            onStreamFinished: fileCheck.settle(text.split("\n").filter(line => line !== ""))
        }
        onRunningChanged: {
            if (!running)
                fileCheck.settle(null);
        }
    }

    Process {
        id: focusProbe

        property var names: []

        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let clients = [];
                try {
                    clients = JSON.parse(text);
                } catch (error) {
                    return;
                }
                const address = NotificationLogic.appWindow(clients, focusProbe.names);
                if (address !== "")
                    Hyprland.dispatch(`hl.dsp.focus({ window = "address:${address}" })`);
            }
        }
    }

    Connections {
        target: HyprlandService

        function onCoverageKnownChanged(): void {
            root.finishPresents();
        }
    }

    Timer {
        id: restartTimer

        interval: 200
        repeat: true
        running: root.serverStarted && !root.enabled
        onTriggered: {
            if (Config.dirty || Config.saving || Config.saveQueued)
                return;
            stop();
            root.restartShell();
        }
    }

    onHistoryLimitChanged: saveTimer.restart()
    onPopupsChanged: {
        if (root.popups.length === 0) {
            root.overFullscreenMonitor = "";
            root.popupsPaused = false;
        }
    }
}
