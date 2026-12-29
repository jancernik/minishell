pragma ComponentBehavior: Bound

import QtQuick
import QtQml.Models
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
// from the keyboard it takes focus until the pointer is over it. Over a
// fullscreen window NotificationAlerts shows the critical popups in its place.
LiquidDrawerGroup {
    id: root

    property string monitorName: ""
    // Set by the bar while the pointer is over it.
    property bool triggerHovered: false
    property bool centerOpen: false
    property bool touchOpened: false
    property bool keyboardOpened: false
    readonly property bool capturesOutside: (centerOpen && (touchOpened || keyboardOpened)) || typing
    readonly property bool covered: HyprlandService.monitorCovered(root.monitorName)
    readonly property bool popupMonitorHere: NotificationService.popupMonitor === root.monitorName && !root.covered
    readonly property bool popupsHere: root.popupMonitorHere && NotificationService.popups.length > 0
    readonly property bool showsPopups: !root.centerOpen && root.popupsHere
    // Keys of the entries in the center, in its order. The order holds while
    // the center is open, so a click never finds another notification in the
    // place of the last one.
    property var centerOrder: []
    readonly property var centerGroups: NotificationLogic.group(NotificationService.entries, root.centerOrder)
    // New notifications would move what the pointer is on, so they wait until
    // it leaves the list. The bell shows them meanwhile.
    readonly property bool holdsArrivals: root.centerOpen && centerHover.hovered && root.centerGroups.length > 0
    // Groups the user opened in the center.
    property var expandedGroups: []
    property real now: Date.now()
    readonly property bool pointerNear: pointerInside || triggerHovered
    readonly property bool holdsPopups: showsPopups && (pointerInside || typing)
    readonly property string holder: presentationId + "@" + monitorName
    property bool pointerVisited: false
    // Whether the pointer leaving closes the center.
    readonly property bool pointerLeft: root.pointerVisited && !root.pointerNear && !root.touchOpened && !root.typing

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
        root.centerOrder = [];
        root.admit(NotificationService.entries);
        root.expandedGroups = [];
        root.now = Date.now();
        root.centerOpen = true;
        NotificationService.retirePopups();
    }

    // Closes the center, or takes the keyboard from a popup's reply field,
    // which keeps its text.
    function dismiss(): void {
        if (root.centerOpen)
            root.centerOpen = false;
        else
            root.releaseKeyboard();
    }

    // Puts `entries` first in the center. The order keeps each group together,
    // so a group holds its place when its first entry goes.
    function admit(entries: var): void {
        if (entries.length === 0)
            return;
        const order = entries.map(entry => entry.key).concat(root.centerOrder);
        const groups = NotificationLogic.group(NotificationService.entries, order);
        root.centerOrder = groups.reduce((keys, group) => keys.concat(group.entries.map(entry => entry.key)), []);
        NotificationService.markSeen(entries);
    }

    // Critical ones do not wait.
    function admitArrivals(): void {
        if (!root.centerOpen)
            return;
        const known = new Set(root.centerOrder);
        const waits = entry => root.holdsArrivals && entry.urgency !== NotificationLogic.Critical;
        root.admit(NotificationService.entries.filter(entry => !known.has(entry.key) && !waits(entry)));
    }

    function toggleGroup(key: string): void {
        const groups = root.expandedGroups;
        root.expandedGroups = groups.includes(key) ? groups.filter(group => group !== key) : groups.concat([key]);
    }

    readonly property var entryMap: {
        const map = {};
        for (const entry of NotificationService.entries)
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
        for (const group of root.centerGroups) {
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

    // A closing center keeps its view, so it slides away whole; the popups
    // take over only when they show.
    function choosePane(): void {
        if (root.centerOpen)
            root.selectedPaneId = "center";
        else if (root.popupsHere)
            root.selectedPaneId = "popups";
    }

    presentationId: "shell-notifications"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignHCenter
    contentTransition: LiquidDrawerGroup.ContentTransition.Fade
    open: root.centerOpen || (root.popupsHere && popups.ready)
    selectedPaneId: "popups"

    onPopupsHereChanged: root.choosePane()
    onClosed: popups.forget()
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
    }
    onHoldsPopupsChanged: NotificationService.holdPopups(root.holder, root.holdsPopups)
    onHoldsArrivalsChanged: root.admitArrivals()
    Component.onDestruction: {
        if (NotificationService.centerMonitor === root.monitorName)
            NotificationService.centerMonitor = "";
        NotificationService.holdPopups(root.holder, false);
    }

    Connections {
        target: NotificationService

        function onCleared(): void {
            root.centerOpen = false;
        }

        function onEntriesChanged(): void {
            if (NotificationService.entries.length === 0)
                root.centerOpen = false;
            root.admitArrivals();
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.centerOpen || root.typing
        onActivated: root.dismiss()
        // The indicator drawer's Escape is enabled too while it is open.
        onActivatedAmbiguously: root.dismiss()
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
        running: root.centerOpen && root.pointerLeft && !LiquidRegistry.anyModalActive
        onTriggered: root.centerOpen = false
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.presented
        onTriggered: root.now = Date.now()
    }

    NotificationPopups {
        id: popups

        entries: root.popupsHere ? NotificationService.popups : []
        now: root.now
    }

    LiquidDrawerPane {
        paneId: "center"
        implicitWidth: center.implicitWidth
        implicitHeight: center.implicitHeight

        UiDrawerPage {
            id: center

            readonly property bool empty: root.centerGroups.length === 0

            anchors.fill: parent
            implicitWidth: empty ? 260 : 420
            padding: 12
            topPadding: 6
            bottomPadding: empty ? 6 : 12
            maximumHeight: Math.min(760, (root.sceneHeight - root.contactY) * 0.8)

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

                HoverHandler {
                    id: centerHover
                }

                delegate: DelegateChooser {
                    role: "kind"

                    DelegateChoice {
                        roleValue: "title"

                        delegate: UiListSection {
                            id: groupTitle

                            required property int index
                            required property string group
                            required property int count
                            readonly property var shown: root.centerGroups.find(shown => shown.key === group) ?? null
                            // Kept while the title fades out with its group.
                            property string name: ""

                            width: centerList.width
                            first: index === 0
                            title: groupTitle.name || "Other"
                            onShownChanged: {
                                if (groupTitle.shown)
                                    groupTitle.name = groupTitle.shown.entries[0].appName;
                            }
                            meta: String(count)

                            UiIconButton {
                                compact: true
                                variant: "quiet"
                                iconName: "close"
                                accessibleLabel: "Clear " + groupTitle.title
                                onClicked: {
                                    for (const entry of groupTitle.shown?.entries ?? [])
                                        NotificationService.dismiss(entry);
                                }
                            }
                        }
                    }

                    DelegateChoice {
                        roleValue: "card"

                        delegate: NotificationCard {
                            required stacked
                            property real reveal: 1

                            current: root.entryMap[key] ?? null
                            now: root.now
                            width: centerList.width
                            z: centerList.stacking(key, reveal)
                            opacity: reveal
                            showAppName: false
                            onActivated: root.centerOpen = false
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
