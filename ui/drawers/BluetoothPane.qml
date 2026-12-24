pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQml.Models
import qs.services
import qs.theme
import qs.ui.components
import "../../services/BluetoothLogic.js" as BluetoothLogic

// The Bluetooth drawer: the adapter switch, then connected, known and nearby
// devices. Every device keeps one row, which glides to its new section when
// it connects, disconnects or pairs. Nearby devices are searched for on
// request until the pane is left. A known device connects on click; its
// chevron shows Connect and Forget.
UiDrawerPage {
    id: root

    // Set by the drawer while this pane is up.
    property bool active: false
    property string owner: "bluetooth-drawer"
    readonly property bool powered: BluetoothService.powered
    readonly property var deviceMap: {
        const map = {};
        for (const device of BluetoothService.devices)
            map[device.address] = device;
        return map;
    }
    readonly property var entries: {
        return BluetoothLogic.listEntries(BluetoothLogic.arrange(BluetoothService.devices, powered), powered);
    }

    onActiveChanged: {
        if (!root.active) {
            BluetoothService.scan(root.owner, false);
            openRows.clear();
        }
    }
    onPoweredChanged: {
        if (!root.powered)
            openRows.clear();
    }
    Component.onDestruction: BluetoothService.scan(root.owner, false)

    implicitWidth: 380
    maximumHeight: 720

    UiExclusiveGroup {
        id: openRows
    }

    Component {
        id: progress

        UiProgress {
            width: 44
            slim: true
            indeterminate: true
            label: "Working"
        }
    }

    header: UiSectionTitle {
        width: parent.width
        heading: true
        title: "Bluetooth"

        UiSwitch {
            id: power
            text: "Bluetooth"
            enabled: BluetoothService.available
            onToggled: BluetoothService.setEnabled(checked)

            // A click flips the switch itself; the adapter decides.
            Binding {
                target: power
                property: "checked"
                value: BluetoothService.switchedOn
            }
        }
    }

    UiText {
        visible: !BluetoothService.available
        leftPadding: 6
        variant: "detail"
        text: "No Bluetooth adapter"
    }

    UiSectionList {
        id: list
        objectName: "bluetooth-list"
        width: parent.width
        entries: root.entries

        delegate: DelegateChooser {
            role: "kind"

            DelegateChoice {
                roleValue: "title"

                delegate: UiListSection {
                    id: sectionTitle

                    required property int index
                    required property string section

                    width: list.width
                    first: index === 0
                    dimmed: !root.powered
                    title: {
                        if (section === "connected")
                            return "Connected";
                        return section === "nearby" ? "Nearby" : "My devices";
                    }
                    meta: section === "nearby" && BluetoothService.discovering ? "Searching" : ""

                    UiIconButton {
                        id: searchButton
                        visible: sectionTitle.section === "nearby"
                        Layout.preferredHeight: UiMetrics.sectionTitleHeight
                        compact: true
                        variant: "quiet"
                        checkable: true
                        iconName: "search"
                        accessibleLabel: BluetoothService.discovering ? "Stop searching" : "Search for devices"
                        onClicked: BluetoothService.scan(root.owner, !BluetoothService.discovering)

                        // A click flips the button itself; the adapter decides.
                        Binding {
                            target: searchButton
                            property: "checked"
                            value: BluetoothService.discovering
                        }
                    }
                }
            }

            DelegateChoice {
                roleValue: "device"

                delegate: UiDisclosureRow {
                    id: row

                    required property string key
                    required property string section
                    readonly property var device: root.deviceMap[key] ?? null
                    readonly property string failure: BluetoothService.failure(device)
                    readonly property int battery: BluetoothLogic.batteryPercent(device)
                    readonly property bool working: BluetoothLogic.busy(device)
                    property bool confirmingForget: false
                    // Animated by the list as the row comes and goes.
                    property real reveal: 1

                    width: list.width
                    z: list.stacking(key, reveal)
                    enabled: root.powered && device !== null
                    opacity: (root.powered ? 1 : UiMetrics.disabledOpacity) * reveal
                    compact: section !== "connected"
                    group: openRows
                    expandable: section === "connected" || section === "known"
                    headerToggles: section === "connected"
                    title: BluetoothLogic.label(device) || String(device?.name ?? "")
                    iconName: BluetoothLogic.deviceIcon(device?.icon)
                    trailingIcon: section === "connected" ? BluetoothLogic.batteryIcon(battery) : ""
                    trailing: {
                        if (section === "connected")
                            return battery >= 0 ? battery + "%" : "";
                        if (section === "nearby")
                            return failure === "pair" ? "Couldn't pair" : "Pair";
                        return section === "known" && failure === "connect" ? "Couldn't connect" : "";
                    }
                    trailingItem: working && root.powered ? progress : null

                    onOpenChanged: confirmingForget = false
                    onActivated: {
                        if (section === "known")
                            BluetoothService.connect(device);
                        else if (section === "nearby" && device?.pairing)
                            BluetoothService.cancelPair(device);
                        else if (section === "nearby")
                            BluetoothService.pair(device);
                    }
                    Component.onDestruction: {
                        if (openRows.current === row)
                            openRows.clear();
                    }

                    Timer {
                        interval: 4000
                        running: row.confirmingForget
                        onTriggered: row.confirmingForget = false
                    }

                    Row {
                        spacing: UiMetrics.gap

                        UiButton {
                            text: row.section === "connected" ? "Disconnect" : "Connect"
                            available: !row.working
                            onClicked: {
                                if (row.section === "connected")
                                    BluetoothService.disconnect(row.device);
                                else
                                    BluetoothService.connect(row.device);
                            }
                        }
                        UiButton {
                            text: row.confirmingForget ? "Forget device" : "Forget"
                            variant: row.confirmingForget ? "danger" : "quiet"
                            Accessible.description: row.confirmingForget ? "Click again to forget " + row.title : ""
                            onClicked: {
                                if (!row.confirmingForget) {
                                    row.confirmingForget = true;
                                    return;
                                }
                                openRows.clear();
                                BluetoothService.forget(row.device);
                            }
                        }
                    }
                }
            }
        }
    }
}
