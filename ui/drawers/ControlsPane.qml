pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.theme
import qs.ui.components
import "../../services/ControlsLogic.js" as ControlsLogic

// The controls drawer. One brightness level covers every display and opens to a
// level per display.
UiDrawerPage {
    id: root

    // Set by the drawer while this pane is up.
    property bool active: false
    property string owner: "controls-drawer"
    property bool perDisplay: false
    readonly property var displays: BrightnessService.devices
    readonly property var displayNames: {
        const screens = Quickshell.screens.map(screen => ({
                    name: screen.name,
                    x: screen.x,
                    y: screen.y
                }));
        return ControlsLogic.displayNames(displays, screens);
    }
    readonly property bool showsBrightness: BrightnessService.available && displays.length > 0
    readonly property var osdKeys: ControlsLogic.osdKeys(displays)
    readonly property bool several: displays.length > 1
    readonly property bool showsKeyboard: KeyboardBacklightService.available
    readonly property var keyboardChoices: ControlsLogic.keyboardChoices(KeyboardBacklightService.maximum)

    // Asks the drawer to close, before an action that leaves it.
    signal dismissRequested
    // Asks for the power menu, which replaces the drawer.
    signal powerRequested

    readonly property bool hasKeyboard: root.Window.active
    property var _leaving: null

    // Closes the drawer, then runs `action` once the drawer has given up the
    // keyboard. A window that opens earlier does not get it: Hyprland returns
    // it to the window that had it before the drawer.
    function leave(action: var): void {
        root._leaving = action;
        root.dismissRequested();
        if (root.hasKeyboard)
            leaveFallback.restart();
        else
            root.finishLeaving();
    }

    function finishLeaving(): void {
        leaveFallback.stop();
        const action = root._leaving;
        root._leaving = null;
        if (action)
            action();
    }

    onHasKeyboardChanged: {
        if (!root.hasKeyboard)
            root.finishLeaving();
    }

    onActiveChanged: {
        SessionService.watch(root.owner, root.active);
        if (!root.active)
            root.perDisplay = false;
    }
    Component.onDestruction: SessionService.watch(root.owner, false)

    implicitWidth: 380
    maximumHeight: 720

    // Another panel or a popup can keep the keyboard on this surface.
    Timer {
        id: leaveFallback
        interval: 300
        onTriggered: root.finishLeaving()
    }

    // One level slider; `monitor` is a connector or "all".
    component BrightnessRow: UiLevelRow {
        id: level

        property string monitor: "all"
        readonly property int measured: {
            if (level.monitor !== "all")
                return BrightnessService.level(level.monitor);
            return ControlsLogic.sharedLevel(root.displays.map(display => BrightnessService.level(display.connector)));
        }

        width: parent?.width ?? 0
        leftPadding: 6
        rightPadding: UiMetrics.rowPadding - 4
        labelWidth: 56
        enabled: measured >= 0
        value: Math.max(0, measured)
        formatValue: number => measured < 0 ? "–" : Math.round(number) + "%"
        accessibleName: monitor === "all" ? "Brightness" : "Brightness of " + (label || monitor)
        onMoved: value => BrightnessService.set(level.monitor, Math.round(value))
    }

    header: UiSectionTitle {
        width: parent.width
        heading: true
        title: "Controls"
    }

    Column {
        width: parent.width
        spacing: 16

        // Siblings slide as the display levels open and close.
        move: Transition {
            enabled: UiMetrics.animate

            UiNumberMotion {
                properties: "y"
                duration: UiMetrics.layoutDuration
            }
        }

        Column {
            width: parent.width
            visible: root.showsBrightness || root.showsKeyboard
            spacing: UiMetrics.rowGap

            UiSectionTitle {
                width: parent.width
                title: "Brightness"
            }
            UiCard {
                width: parent.width

                BrightnessRow {
                    visible: root.showsBrightness
                    monitor: root.several ? "all" : root.displays[0]?.connector ?? "all"
                    iconName: "brightness"
                }
                // A few steps are a choice; a fine-grained LED gets a level.
                Item {
                    width: parent?.width ?? 0
                    height: UiMetrics.minimumTarget + 8
                    visible: root.showsKeyboard && root.keyboardChoices.length > 0

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: UiMetrics.rowPadding - 4
                        spacing: 6

                        UiIconButton {
                            variant: "quiet"
                            iconName: "keyboard"
                            Accessible.ignored: true
                        }
                        UiSegmented {
                            id: keyboardChoice
                            Layout.fillWidth: true
                            model: root.keyboardChoices
                            Accessible.name: "Keyboard backlight"
                            onActivated: index => KeyboardBacklightService.set(index)

                            // Selecting writes `currentIndex`; keys change the level too.
                            Binding {
                                target: keyboardChoice
                                property: "currentIndex"
                                value: KeyboardBacklightService.level
                            }
                        }
                    }
                }
                UiLevelRow {
                    width: parent?.width ?? 0
                    visible: root.showsKeyboard && root.keyboardChoices.length === 0
                    leftPadding: 6
                    rightPadding: UiMetrics.rowPadding - 4
                    iconName: "keyboard"
                    to: Math.max(1, KeyboardBacklightService.maximum)
                    value: Math.max(0, KeyboardBacklightService.level)
                    formatValue: number => Math.round(number / to * 100) + "%"
                    accessibleName: "Keyboard backlight"
                    onMoved: value => KeyboardBacklightService.set(Math.round(value))
                }
            }
            UiSectionTitle {
                width: parent.width
                visible: root.several && root.showsBrightness
                title: "Displays"
                disclosure: true
                expanded: root.perDisplay
                disclosureLabel: "Each display"
                onToggled: root.perDisplay = !root.perDisplay
            }
            // Takes its full height at once, so the rows below slide with the
            // page, while the card is uncovered over the same time.
            Item {
                width: parent.width
                height: root.perDisplay ? displayCard.implicitHeight : 0
                visible: root.several && root.showsBrightness && fold.height > 0

                Item {
                    id: fold
                    width: parent.width
                    height: root.perDisplay ? displayCard.implicitHeight : 0
                    clip: height < displayCard.implicitHeight
                    opacity: root.perDisplay ? 1 : 0

                    Behavior on height {
                        enabled: UiMetrics.animate

                        UiNumberMotion {
                            duration: UiMetrics.layoutDuration
                        }
                    }
                    Behavior on opacity {
                        enabled: UiMetrics.animate

                        UiNumberMotion {
                            duration: UiMetrics.layoutDuration
                        }
                    }

                    UiCard {
                        id: displayCard
                        width: parent.width

                        Repeater {
                            model: root.several ? root.displays : []

                            delegate: BrightnessRow {
                                required property var modelData

                                monitor: modelData.connector
                                label: root.displayNames[modelData.connector] ?? modelData.connector
                            }
                        }
                    }
                }
            }
        }

        Row {
            id: toggles
            width: parent.width
            spacing: UiMetrics.rowGap

            UiStatusRow {
                id: keepAwake
                width: (toggles.width - toggles.spacing) / 2
                checkable: true
                rightPadding: 6
                title: "Keep awake"
                detail: checked ? "On" : "Off"
                iconName: "keep-awake"
                onToggled: SessionService.setKeepAwake(checked)

                Binding {
                    target: keepAwake
                    property: "checked"
                    value: SessionService.keepAwake
                }
            }
            UiStatusRow {
                id: airplane
                width: (toggles.width - toggles.spacing) / 2
                checkable: true
                enabled: SessionService.airplane !== null
                rightPadding: 6
                title: "Airplane mode"
                detail: checked ? "On" : "Off"
                iconName: "airplane"
                onToggled: SessionService.setAirplane(checked)

                Binding {
                    target: airplane
                    property: "checked"
                    value: SessionService.airplane === true
                }
            }
        }

        Item {
            width: parent.width
            height: actions.height + 11

            Rectangle {
                width: parent.width
                height: 1
                color: UiPalette.line
                opacity: 0.45
            }

            Row {
                id: actions
                y: 11
                width: parent.width
                spacing: 4

                UiIconButton {
                    variant: "quiet"
                    iconName: "settings"
                    accessibleLabel: "Settings"
                    onClicked: root.leave(SessionService.openSettings)
                }
                Item {
                    width: actions.width - x - lock.width - power.width - actions.spacing * 2
                    height: 1
                }
                UiIconButton {
                    id: lock
                    variant: "quiet"
                    iconName: "lock"
                    accessibleLabel: "Lock"
                    onClicked: root.leave(SessionService.lock)
                }
                UiIconButton {
                    id: power
                    iconName: "power"
                    accessibleLabel: "Power"
                    onClicked: root.powerRequested()
                }
            }
        }
    }
}
