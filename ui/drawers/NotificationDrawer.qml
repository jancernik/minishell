pragma ComponentBehavior: Bound

import QtQuick
import QtQml.Models
import Quickshell
import qs.liquid
import qs.services
import qs.theme
import qs.ui.components
import "../../services/NotificationLogic.js" as NotificationLogic

// Notifications at the top center, under the clock. New notifications pop up
// on the monitor NotificationService picks; the clock opens the center with
// every notification grouped by app, and opening it retires the popups. The
// center closes from the clock, from Escape, or shortly after the pointer
// leaves it and the bar. Opened by touch it closes from a tap outside; opened
// from the keyboard it takes focus until the pointer moves.
LiquidDrawerGroup {
    id: root

    property string monitorName: ""
    // Set by the bar while the pointer is over it.
    property bool triggerHovered: false
    // Whether the drawer attaches below the bar or to the screen edge.
    property bool barAttached: Theme.barSolid
    property bool centerOpen: false
    property bool touchOpened: false
    property bool keyboardOpened: false
    readonly property bool capturesOutside: centerOpen && (touchOpened || keyboardOpened)
    readonly property bool popupMonitorHere: NotificationService.popupMonitor === root.monitorName
    readonly property bool popupsHere: root.popupMonitorHere && NotificationService.popups.length > 0
    readonly property bool showsPopups: !root.centerOpen && root.popupsHere
    readonly property bool fullscreenHere: NotificationService.overFullscreenMonitor === root.monitorName
    // A critical popup shows here over a fullscreen window.
    readonly property bool overFullscreen: root.showsPopups && root.fullscreenHere
    // Kept while the drawer closes, so the last card leaves with it.
    property var popupEntries: []
    // Cards finish their layout a frame after they are added; a closed
    // drawer waits for it, so it opens at their final height.
    property bool popupsLaidOut: false
    // Groups the user opened in the center.
    property var expandedGroups: []
    property real now: Date.now()
    readonly property bool pointerNear: pointerInside || triggerHovered
    readonly property bool holdsPopups: showsPopups && pointerInside
    property bool pointerVisited: false
    readonly property bool pointerLeft: root.pointerVisited && !root.pointerNear

    function toggleCenter(touch: bool): void {
        if (!NotificationService.enabled)
            return;
        if (root.centerOpen) {
            root.centerOpen = false;
            return;
        }
        root.touchOpened = touch;
        root.keyboardOpened = false;
        root.openCenter();
    }

    function toggleFromKeyboard(): void {
        if (!NotificationService.enabled)
            return;
        if (root.centerOpen) {
            root.centerOpen = false;
            return;
        }
        root.touchOpened = false;
        root.openCenter();
        root.keyboardOpened = true;
        root.forceActiveFocus();
        root.grabsKeyboard = true;
        focusRelax.restart();
    }

    function openCenter(): void {
        NotificationService.markSeen();
        root.expandedGroups = [];
        root.now = Date.now();
        root.centerOpen = true;
        NotificationService.retirePopups();
    }

    function activate(entry: var): void {
        NotificationService.activate(entry);
        if (root.centerOpen)
            root.centerOpen = false;
    }

    function toggleGroup(key: string): void {
        const groups = root.expandedGroups;
        root.expandedGroups = groups.includes(key) ? groups.filter(group => group !== key) : groups.concat([key]);
    }

    readonly property var entryMap: {
        const map = {};
        for (const entry of NotificationService.entries.concat(root.popupEntries))
            map[entry.key] = entry;
        return map;
    }
    readonly property var centerRows: {
        const rows = [];
        const row = (key, kind, group, stacked, count) => rows.push({
                key: key,
                kind: kind,
                group: group,
                stacked: stacked,
                count: count
            });
        for (const group of NotificationService.groups) {
            const collapsed = group.entries.length >= 3 && !root.expandedGroups.includes(group.key);
            row("title:" + group.key, "title", group.key, false, group.entries.length);
            const shown = collapsed ? group.entries.slice(0, 1) : group.entries;
            for (const entry of shown)
                row(entry.key, "card", group.key, collapsed, 0);
            if (group.entries.length >= 3)
                row("more:" + group.key, "more", group.key, false, group.entries.length - 1);
        }
        return rows;
    }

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

    function latestIn(group: string): var {
        return NotificationService.groups.find(candidate => candidate.key === group)?.entries[0] ?? null;
    }

    // A closing center keeps its view, so it slides away whole; the popups
    // take over only when they show.
    function choosePane(): void {
        if (root.centerOpen)
            root.selectedPaneId = "center";
        else if (root.popupsHere)
            root.selectedPaneId = "popups";
    }

    // The list lays out at once, so an opening drawer measures its cards.
    function syncPopups(): void {
        if (!root.popupMonitorHere || NotificationService.popups.length === 0)
            return;
        root.popupEntries = NotificationService.popups.slice();
        popupList.forceLayout();
        if (!root.popupsLaidOut && !layoutFrame.running)
            layoutFrame.start();
    }

    presentationId: "shell-notifications"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignHCenter
    topContactY: root.barAttached ? Theme.barHeight : 0
    inset: topContactY
    contentTransition: LiquidDrawerGroup.ContentTransition.Fade
    open: root.centerOpen || (root.popupsHere && root.popupsLaidOut)
    selectedPaneId: "popups"

    onPopupsHereChanged: {
        root.syncPopups();
        root.choosePane();
    }
    onClosed: {
        root.popupsLaidOut = false;
        if (!root.popupsHere)
            root.popupEntries = [];
    }
    onPointerNearChanged: {
        if (root.pointerNear)
            root.keyboardOpened = false;
        if (root.pointerNear && root.presented)
            root.pointerVisited = true;
    }
    onCenterOpenChanged: {
        root.choosePane();
        root.pointerVisited = root.centerOpen && root.pointerNear;
        if (root.centerOpen)
            NotificationService.centerMonitor = root.monitorName;
        else if (NotificationService.centerMonitor === root.monitorName)
            NotificationService.centerMonitor = "";
        if (root.centerOpen)
            return;
        root.touchOpened = false;
        root.keyboardOpened = false;
        root.syncPopups();
    }
    onHoldsPopupsChanged: NotificationService.popupsPaused = root.holdsPopups
    Component.onDestruction: {
        if (NotificationService.centerMonitor === root.monitorName)
            NotificationService.centerMonitor = "";
        if (root.holdsPopups)
            NotificationService.popupsPaused = false;
    }

    Connections {
        target: NotificationService

        function onPopupsChanged(): void {
            root.syncPopups();
        }

        function onCleared(): void {
            root.centerOpen = false;
        }

        function onEntriesChanged(): void {
            if (NotificationService.entries.length === 0)
                root.centerOpen = false;
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.centerOpen
        onActivated: root.centerOpen = false
        // The indicator drawer's Escape is enabled too while it is open.
        onActivatedAmbiguously: root.centerOpen = false
    }

    Timer {
        id: layoutFrame
        interval: 20
        onTriggered: root.popupsLaidOut = true
    }

    // Exclusive focus withholds pointer input from other surfaces, so the
    // grab only takes focus and then relaxes to on demand.
    Timer {
        id: focusRelax
        interval: 100
        onTriggered: root.grabsKeyboard = false
    }

    Timer {
        interval: 400
        running: root.centerOpen && !root.touchOpened && root.pointerLeft && !LiquidRegistry.anyModalActive
        onTriggered: root.centerOpen = false
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.presented
        onTriggered: root.now = Date.now()
    }

    component Card: UiNotificationCard {
        id: card

        required property string key
        readonly property var entry: root.entryMap[key] ?? null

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
            if (card.entry)
                root.activate(card.entry);
        }
        onDismissed: {
            if (card.entry)
                NotificationService.dismiss(card.entry);
        }
        onActionInvoked: identifier => {
            if (card.entry)
                NotificationService.invoke(card.entry, identifier);
        }
        onReplied: text => {
            if (card.entry)
                NotificationService.reply(card.entry, text);
        }
    }

    LiquidDrawerPane {
        paneId: "popups"
        implicitWidth: 400
        implicitHeight: popupList.implicitHeight + 22

        UiSectionList {
            id: popupList

            x: 12
            y: 10
            width: parent.width - 24
            entries: root.popupEntries.map(entry => ({
                        key: entry.key
                    }))

            delegate: Card {
                property real reveal: 1

                width: popupList.width
                z: popupList.stacking(key, reveal)
                opacity: reveal
            }
        }
    }

    LiquidDrawerPane {
        paneId: "center"
        implicitWidth: center.implicitWidth
        implicitHeight: center.implicitHeight

        UiDrawerPage {
            id: center

            readonly property bool empty: NotificationService.entries.length === 0

            anchors.fill: parent
            implicitWidth: empty ? 260 : 420
            padding: 12
            topPadding: 6
            bottomPadding: empty ? 6 : 12
            maximumHeight: Math.min(760, (root.sceneHeight - root.inset) * 0.8)

            // An empty center is one centered line; otherwise a title with
            // Clear all.
            header: Item {
                width: parent.width
                implicitHeight: headerTitle.implicitHeight

                UiSectionTitle {
                    id: headerTitle

                    width: parent.width
                    heading: true
                    title: "Notifications"
                    opacity: center.empty ? 0 : 1
                    visible: opacity > 0

                    Behavior on opacity {
                        enabled: UiMetrics.animate

                        UiNumberMotion {}
                    }

                    UiButton {
                        variant: "quiet"
                        text: "Clear all"
                        onClicked: NotificationService.clear()
                    }
                }

                UiText {
                    anchors.fill: parent
                    variant: "body"
                    color: UiPalette.muted
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "No notifications"
                    opacity: center.empty ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity {
                        enabled: UiMetrics.animate

                        UiNumberMotion {}
                    }
                }
            }

            UiSectionList {
                id: centerList

                width: parent.width
                entries: root.centerRows

                delegate: DelegateChooser {
                    role: "kind"

                    DelegateChoice {
                        roleValue: "title"

                        delegate: UiListSection {
                            id: groupTitle

                            required property int index
                            required property string group
                            required property int count
                            readonly property var latest: root.latestIn(group)

                            width: centerList.width
                            first: index === 0
                            title: groupTitle.latest?.appName || "Other"
                            meta: String(count)

                            UiIconButton {
                                compact: true
                                variant: "quiet"
                                iconName: "close"
                                accessibleLabel: "Clear " + groupTitle.title
                                onClicked: NotificationService.clearGroup(groupTitle.group)
                            }
                        }
                    }

                    DelegateChoice {
                        roleValue: "card"

                        delegate: Card {
                            required stacked
                            property real reveal: 1

                            width: centerList.width
                            z: centerList.stacking(key, reveal)
                            opacity: reveal
                            showAppName: false
                        }
                    }

                    DelegateChoice {
                        roleValue: "more"

                        delegate: UiButton {
                            id: more

                            required property string group
                            required property int count
                            readonly property bool open: root.expandedGroups.includes(group)
                            property real reveal: 1

                            x: UiMetrics.iconTileSize + 10
                            implicitHeight: UiMetrics.sectionTitleHeight
                            variant: "quiet"
                            opacity: reveal
                            text: open ? "Show less" : count + " more"
                            onClicked: root.toggleGroup(group)
                        }
                    }
                }
            }
        }
    }
}
