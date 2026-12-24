pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.theme
import qs.ui.components
import "../../services/BatteryLogic.js" as BatteryLogic

// The battery drawer: the level and its estimate, the last 24 hours with
// the spans plugged in, the power mode, and the last full charge and health.
UiDrawerPage {
    id: root

    // Set by the drawer while this pane is up.
    property bool active: false
    property string owner: "battery-drawer"
    // Seconds; advanced each minute so the graph's right edge stays now.
    property real now: Date.now() / 1000
    readonly property real span: 24 * 3600
    readonly property bool twelveHour: Theme.clockFormat.includes("AP")
    readonly property var known: BatteryService.history
    readonly property var points: BatteryLogic.points(known, now - span, now, BatteryService.percent)
    readonly property var bands: {
        const pluggedNow = BatteryLogic.plugged(BatteryService.state) || !BatteryService.runsOnBattery;
        return BatteryLogic.bands(known, now - span, now, pluggedNow);
    }
    readonly property real lastFull: BatteryLogic.lastFull(known)
    readonly property string estimate: {
        return BatteryLogic.estimate(BatteryService.state, BatteryService.timeToEmpty, BatteryService.timeToFull);
    }
    readonly property var modes: {
        const list = [
            {
                label: "Saver",
                value: 0,
                icon: "power-saver"
            },
            {
                label: "Balanced",
                value: 1,
                icon: "power-balanced"
            }
        ];
        if (BatteryService.hasPerformance)
            list.push({
                label: "Performance",
                value: 2,
                icon: "power-performance"
            });
        return list;
    }

    onActiveChanged: {
        if (root.active)
            root.now = Date.now() / 1000;
        BatteryService.watch(root.owner, root.active);
    }
    Component.onDestruction: BatteryService.watch(root.owner, false)

    implicitWidth: 380
    maximumHeight: 720

    Timer {
        interval: 60000
        repeat: true
        running: root.active
        onTriggered: root.now = Date.now() / 1000
    }

    // A label and its value, inside a card.
    component InfoRow: Item {
        property alias label: name.text
        property alias value: amount.text

        width: parent?.width ?? 0
        height: 48

        UiText {
            id: name
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            font.weight: Font.Medium
            font.pixelSize: 13
        }
        UiText {
            id: amount
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            variant: "value"
            color: UiPalette.muted
        }
    }

    header: UiSectionTitle {
        width: parent.width
        heading: true
        title: "Battery"
        meta: BatteryService.present ? BatteryLogic.stateText(BatteryService.state, BatteryService.runsOnBattery) : ""
    }

    UiText {
        visible: !BatteryService.present
        leftPadding: 6
        variant: "detail"
        text: "No battery"
    }

    Item {
        objectName: "battery-level"
        visible: BatteryService.present
        width: parent.width
        height: number.implicitHeight

        UiText {
            id: number
            variant: "value"
            font.pixelSize: 38
            font.letterSpacing: -0.4
            text: BatteryService.percent
            Accessible.name: BatteryService.percent + " percent"
        }
        UiText {
            id: percentSign
            anchors.left: number.right
            anchors.leftMargin: 2
            anchors.baseline: number.baseline
            font.pixelSize: 20
            font.weight: Font.DemiBold
            color: UiPalette.muted
            text: "%"
            Accessible.ignored: true
        }
        UiText {
            anchors.left: percentSign.right
            anchors.leftMargin: 14
            anchors.right: parent.right
            anchors.baseline: number.baseline
            variant: "title"
            text: root.estimate
        }
    }

    UiCard {
        width: parent.width
        visible: BatteryService.present && root.points.length > 1

        Item {
            width: parent.width
            height: graphColumn.implicitHeight + 28

            Column {
                id: graphColumn
                x: 14
                y: 14
                width: parent.width - 28
                spacing: 10

                UiText {
                    variant: "detail"
                    text: "Last 24 hours"
                }
                UiLevelGraph {
                    width: parent.width
                    points: root.points
                    bands: root.bands
                    timeFrom: root.now - root.span
                    timeTo: root.now
                    labels: BatteryLogic.labels(root.now, 24, 5, root.twelveHour)
                    accessibleName: "Battery level over the last 24 hours, now " + BatteryService.percent + "%"
                }
            }
        }
    }

    Column {
        width: parent.width
        spacing: UiMetrics.rowGap

        UiSectionTitle {
            width: parent.width
            title: "Power mode"
        }
        UiSegmented {
            width: parent.width
            model: root.modes
            currentIndex: Math.max(0, root.modes.findIndex(mode => mode.value === BatteryService.profile))
            Accessible.name: "Power mode"
            onActivated: index => BatteryService.setProfile(root.modes[index].value)
        }
    }

    UiCard {
        width: parent.width
        visible: BatteryService.present && (lastFullRow.visible || healthRow.visible)

        InfoRow {
            id: lastFullRow
            visible: isFinite(root.lastFull)
            label: "Last full charge"
            value: BatteryLogic.whenText(root.lastFull, root.now, root.twelveHour)
        }
        InfoRow {
            id: healthRow
            visible: BatteryService.health >= 0
            label: "Health"
            value: BatteryService.health + "%"
        }
    }
}
