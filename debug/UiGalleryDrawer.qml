pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import qs.liquid
import qs.services
import qs.theme
import qs.ui.components
import "../services/AudioLogic.js" as AudioLogic
import "../services/IndicatorLogic.js" as IndicatorLogic
import "../ui/components/IconGlyphs.js" as IconGlyphs

LiquidDrawer {
    id: root

    property bool wifiOn: true
    property string network: "Studio 5G"
    property bool passwordError: false
    property real volume: 62
    property bool muted: false
    property bool bluetoothBusy: false
    property bool bluetoothPaired: false
    property bool bluetoothFailed: false
    property int bluetoothAttempts: 0
    property bool notificationVisible: true
    property bool notificationAction: false
    property bool powerConfirm: false
    property bool drawerBluetooth: true
    property bool drawerMuted: false
    property real drawerLevel: 62
    property var drawerDisplays: [60, 75, 45]
    property bool drawerHistory: true
    // Battery charge over 24 hours, as the battery drawer mockup shows it.
    readonly property var drawerCharge: [[0, 38], [1, 36], [2.6, 100], [10, 100], [15, 72], [16.5, 95], [24, 64]]
    property string searchText: ""
    property bool clockVisible: true
    property int clockFormat: 0
    property real clockSize: 15
    property int clockFont: 0
    property color accent: "#df9540"
    readonly property color accentDefault: "#df9540"

    readonly property real topBoundaryY: Theme.barSolid ? Theme.barHeight : 0

    // Indicator states first, then every other registry icon by name.
    readonly property var iconGroups: {
        const indicators = IndicatorLogic.catalog();
        const shown = new Set();
        indicators.forEach(group => group.states.forEach(state => shown.add(state.icon)));
        const others = IconGlyphs.names().filter(name => !shown.has(name)).map(name => ({
                    label: name,
                    icon: name,
                    dimmed: false
                }));
        return indicators.concat([
            {
                title: "Shell",
                states: others
            }
        ]);
    }
    readonly property var iconNames: IconGlyphs.names()
    readonly property int coveredIcons: {
        const covered = name => FontCatalog.supports(UiPalette.iconFontFamily, IconGlyphs.glyph(name));
        return root.iconNames.filter(covered).length;
    }

    function stepIconFont(delta: int): void {
        const families = FontCatalog.families;
        if (families.length === 0)
            return;
        const index = families.indexOf(UiPalette.iconFontFamily);
        const count = families.length;
        const fromNone = delta > 0 ? 0 : count - 1;
        const next = index < 0 ? fromNone : (index + delta + count) % count;
        Config.setValue("palette.iconFontFamily", families[next]);
    }

    function pairSpeaker(): void {
        if (root.bluetoothBusy || root.bluetoothPaired)
            return;
        root.bluetoothAttempts++;
        root.bluetoothBusy = true;
        root.bluetoothFailed = false;
        pairTimer.restart();
    }

    presentationId: "debug-ui-components"
    wantsKeyboardFocus: true
    edge: LiquidDrawer.Edge.Right
    alignment: Qt.AlignTop
    topContactY: topBoundaryY
    offset: topBoundaryY
    contentWidth: 396
    contentHeight: Math.max(1, sceneHeight - topBoundaryY)

    onOpened: Qt.callLater(() => closeButton.forceActiveFocus(Qt.TabFocusReason))

    component IconTile: Item {
        id: tile

        property string iconName: ""
        property string label: ""
        property bool dimmed: false
        property bool attention: false

        height: 62
        Accessible.role: Accessible.StaticText
        Accessible.name: tile.label + (tile.label === tile.iconName ? "" : ", " + tile.iconName)

        UiTonalFill {
            anchors.fill: parent
            radius: UiMetrics.radius
        }
        UiIcon {
            id: tileIcon
            anchors.horizontalCenter: parent.horizontalCenter
            y: 10
            name: tile.iconName
            iconSize: 22
            color: tile.attention ? UiPalette.attention : UiPalette.foreground
            opacity: tile.dimmed ? 0.4 : 1
        }
        UiText {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 6
            }
            horizontalAlignment: Text.AlignHCenter
            color: UiPalette.muted
            font.pixelSize: 10
            text: tile.label
        }
        Rectangle {
            anchors {
                top: parent.top
                right: parent.right
                margins: 6
            }
            width: 6
            height: 6
            radius: 3
            color: UiPalette.attention
            visible: !tileIcon.fontGlyphAvailable
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.presented
        onActivated: root.hide()
    }

    Timer {
        id: pairTimer
        interval: 850
        onTriggered: {
            root.bluetoothBusy = false;
            root.bluetoothFailed = root.bluetoothAttempts === 1;
            root.bluetoothPaired = !root.bluetoothFailed;
        }
    }

    UiDrawerPage {
        id: page
        anchors.fill: parent
        topPadding: Theme.barSolid ? 22 : Theme.barHeight + 19
        bottomPadding: 14
        headerSpacing: 0

        header: Row {
            width: parent.width
            height: 56
            spacing: UiMetrics.gap

            Column {
                width: parent.width - closeButton.width - UiMetrics.gap
                spacing: 4
                UiText {
                    variant: "section"
                    text: "UI / Components"
                }
                UiText {
                    variant: "title"
                    font.pixelSize: 20
                    text: "Living parts"
                }
            }
            UiIconButton {
                id: closeButton
                iconName: "close"
                variant: "quiet"
                accessibleLabel: "Close component gallery"
                onClicked: root.hide()
            }
        }

        Column {
            id: examples
            width: page.contentWidth
            spacing: UiMetrics.gap

            UiText {
                width: parent.width
                variant: "detail"
                text: "Actual QML controls. Examples are local to this drawer; palette and icon-font settings affect the shell live."
            }
            UiSectionTitle {
                width: parent.width
                title: "Forms"
                meta: "Local only"
            }
            UiField {
                width: parent.width
                leadingIcon: "search"
                clearable: true
                placeholderText: "Search settings"
                Accessible.name: "Search settings"
                text: root.searchText
                onTextEdited: root.searchText = text
                onCleared: root.searchText = ""
            }
            UiCard {
                width: parent.width
                UiControlRow {
                    width: parent.width
                    title: "Show clock"
                    UiSwitch {
                        text: "Show clock"
                        checked: root.clockVisible
                        onToggled: root.clockVisible = checked
                    }
                }
                UiControlRow {
                    width: parent.width
                    title: "Format"
                    nested: true
                    enabled: root.clockVisible
                    modified: root.clockFormat !== 0
                    controlWidth: 150
                    onResetRequested: root.clockFormat = 0
                    UiSegmented {
                        Layout.fillWidth: true
                        model: ["24 hour", "12 hour"]
                        currentIndex: root.clockFormat
                        Accessible.name: "Clock format"
                        onActivated: index => root.clockFormat = index
                    }
                }
                UiControlRow {
                    width: parent.width
                    title: "Size"
                    nested: true
                    enabled: root.clockVisible
                    modified: root.clockSize !== 15
                    controlWidth: 210
                    onResetRequested: root.clockSize = 15
                    UiSlider {
                        Layout.fillWidth: true
                        from: 10
                        to: 28
                        value: root.clockSize
                        Accessible.name: "Clock size"
                        onMoved: root.clockSize = value
                    }
                    UiNumberField {
                        Layout.preferredWidth: 72
                        from: 10
                        to: 28
                        suffix: "px"
                        value: root.clockSize
                        Accessible.name: "Clock size value"
                        onValueModified: number => root.clockSize = number
                    }
                }
                UiControlRow {
                    width: parent.width
                    title: "Font"
                    nested: true
                    enabled: root.clockVisible
                    controlWidth: 190
                    UiSelect {
                        Layout.fillWidth: true
                        model: ["Noto Sans", "JetBrains Mono", "Iosevka"]
                        currentIndex: root.clockFont
                        Accessible.name: "Clock font"
                        onActivated: index => root.clockFont = index
                    }
                }
            }
            UiCard {
                width: parent.width
                UiControlRow {
                    width: parent.width
                    title: "Attention"
                    modified: !Qt.colorEqual(root.accent, root.accentDefault)
                    onResetRequested: root.accent = root.accentDefault
                    UiColorButton {
                        id: accentButton
                        text: "Attention color"
                        color: root.accent
                        active: accentPicker.visible
                        onClicked: accentPicker.toggleFor(accentButton, root.accent, "Attention")
                    }
                }
            }
            UiColorPicker {
                id: accentPicker
                onEdited: value => root.accent = value
            }
            UiStateMessage {
                width: parent.width
                inline: true
                isError: true
                title: "config.toml has an error"
                detail: "Line 14: expected a value. The last valid settings stay active."
            }
            UiSectionTitle {
                width: parent.width
                title: "Actions"
                meta: "default / disabled"
            }
            Flow {
                width: parent.width
                spacing: UiMetrics.gap
                UiButton {
                    text: "Connect"
                    variant: "primary"
                }
                UiButton {
                    text: "Details"
                }
                UiButton {
                    text: "Later"
                    variant: "quiet"
                }
                UiButton {
                    text: "Remove"
                    variant: "danger"
                }
                UiButton {
                    text: "Unavailable"
                    available: false
                }
            }
            UiSectionTitle {
                width: parent.width
                title: "Network"
                meta: root.wifiOn ? "On" : "Off"
            }
            UiCard {
                width: parent.width
                UiControlRow {
                    width: parent.width
                    title: "Wi-Fi"
                    detail: root.wifiOn ? "Connected to " + root.network : "Wireless is off"
                    UiSwitch {
                        text: "Wi-Fi"
                        checked: root.wifiOn
                        onToggled: root.wifiOn = checked
                    }
                }
            }
            UiStatusRow {
                width: parent.width
                title: "Studio 5G"
                detail: "Secured · 88% signal"
                iconName: "wifi"
                selected: root.wifiOn && root.network === title
                enabled: root.wifiOn
                onClicked: root.network = title
            }
            UiStatusRow {
                width: parent.width
                title: "Workshop"
                detail: "Saved · 78% signal"
                iconName: "wifi"
                selected: root.wifiOn && root.network === title
                enabled: root.wifiOn
                onClicked: root.network = title
            }
            UiField {
                id: password
                width: parent.width
                password: true
                placeholderText: "Network password"
                Accessible.name: "Network password"
                errorText: root.passwordError ? "Enter at least 8 characters" : ""
                onTextEdited: root.passwordError = false
            }
            UiButton {
                text: "Try password"
                onClicked: root.passwordError = password.text.length < 8
            }
            UiSectionTitle {
                width: parent.width
                title: "Sound"
                meta: Math.round(root.volume) + "%"
            }
            UiSlider {
                width: parent.width
                value: root.volume
                Accessible.name: "Output volume"
                onMoved: root.volume = value
            }
            UiProgress {
                width: parent.width
                value: root.volume
                label: "Output level"
            }
            UiProgress {
                width: parent.width
                value: root.volume
                slim: true
                label: "Slim output level"
            }
            UiCard {
                width: parent.width
                UiControlRow {
                    width: parent.width
                    title: "Mute output"
                    UiSwitch {
                        text: "Mute output"
                        checked: root.muted
                        onToggled: root.muted = checked
                    }
                }
            }
            Controls.ButtonGroup {
                id: deviceGroup
            }
            UiSelectRow {
                width: parent.width
                text: "Built-in speakers"
                detail: "Current output"
                iconName: "volume"
                checked: true
                Controls.ButtonGroup.group: deviceGroup
            }
            UiSelectRow {
                width: parent.width
                text: "USB headset"
                detail: "Available output"
                iconName: "headphones"
                Controls.ButtonGroup.group: deviceGroup
            }
            UiSectionTitle {
                width: parent.width
                title: "Bluetooth"
                meta: "Local example"
            }
            UiStatusRow {
                width: parent.width
                title: "Studio Headphones"
                detail: "Connected · 74% battery"
                iconName: "headphones"
                selected: true
            }
            UiStatusRow {
                width: parent.width
                title: "Pocket Speaker"
                detail: root.bluetoothPaired ? "Paired" : "Nearby · Ready to pair"
                iconName: "speaker"
                selected: root.bluetoothPaired
                onClicked: root.pairSpeaker()
            }
            UiButton {
                text: root.bluetoothPaired ? "Paired" : root.bluetoothFailed ? "Retry pairing" : "Pair Pocket Speaker"
                busy: root.bluetoothBusy
                available: !root.bluetoothPaired
                onClicked: root.pairSpeaker()
            }
            UiStateMessage {
                width: parent.width
                visible: root.bluetoothFailed
                title: "Could not pair Pocket Speaker"
                detail: "Try again while the device is discoverable."
                isError: true
            }
            UiStateMessage {
                width: parent.width
                title: "No nearby devices"
                detail: "Turn on discovery to look for devices."
                iconName: "bluetooth"
            }
            UiProgress {
                width: parent.width
                indeterminate: true
                label: "Scanning for devices"
            }
            UiSectionTitle {
                width: parent.width
                title: "Notifications"
                meta: root.notificationVisible ? "1 item" : "Empty"
            }
            UiNotificationCard {
                width: parent.width
                visible: root.notificationVisible
                appName: "hyprshot"
                age: "now"
                summary: "Image saved"
                body: "Screenshot added to <b>Pictures</b>. Open its folder or dismiss this update."
                actions: [
                    {
                        identifier: "open",
                        text: "Open folder"
                    }
                ]
                onActionInvoked: root.notificationAction = true
                onDismissed: {
                    root.notificationVisible = false;
                    root.notificationAction = false;
                }
            }
            UiStateMessage {
                width: parent.width
                visible: root.notificationAction
                iconName: "image"
                title: "Folder action preview"
                detail: "No files were opened."
            }
            UiButton {
                visible: !root.notificationVisible
                text: "Restore example"
                onClicked: root.notificationVisible = true
            }
            UiSectionTitle {
                width: parent.width
                title: "Session"
                meta: "Preview only"
            }
            Row {
                width: parent.width
                spacing: UiMetrics.gap
                UiPowerChoice {
                    width: (parent.width - UiMetrics.gap) / 2
                    text: "Lock"
                    iconName: "lock"
                    onClicked: root.powerConfirm = true
                }
                UiPowerChoice {
                    width: (parent.width - UiMetrics.gap) / 2
                    text: "Shut down"
                    iconName: "power"
                    destructive: true
                    onClicked: root.powerConfirm = true
                }
            }
            UiStateMessage {
                width: parent.width
                visible: root.powerConfirm
                iconName: "power"
                title: "Preview only"
                detail: "No system action will run."
            }
            UiButton {
                visible: root.powerConfirm
                text: "Cancel preview"
                variant: "quiet"
                onClicked: root.powerConfirm = false
            }
            UiSectionTitle {
                width: parent.width
                title: "Drawer parts"
            }
            UiSectionTitle {
                width: parent.width
                heading: true
                title: "Bluetooth"
                UiSwitch {
                    text: "Bluetooth"
                    checked: root.drawerBluetooth
                    onToggled: root.drawerBluetooth = checked
                }
            }
            UiStatusRow {
                width: parent.width
                enabled: root.drawerBluetooth
                title: "WH-1000XM4"
                detail: "Connected"
                iconName: "headphones"
                trailingIcon: "battery-80"
                trailing: "80%"
            }
            UiStatusRow {
                width: parent.width
                enabled: root.drawerBluetooth
                title: "JBL Flip 6"
                detail: "Connecting…"
                iconName: "speaker"
                trailingItem: Component {
                    UiProgress {
                        width: 44
                        slim: true
                        indeterminate: true
                        label: "Connecting"
                    }
                }
            }
            UiSelectRow {
                width: parent.width
                compact: true
                text: "Studio"
                iconName: "wifi-fair"
                trailingIcon: "lock"
            }
            Row {
                spacing: UiMetrics.gap
                UiIconButton {
                    variant: "quiet"
                    checkable: true
                    checked: root.drawerMuted
                    iconName: root.drawerMuted ? "mute" : "volume"
                    accessibleLabel: root.drawerMuted ? "Unmute" : "Mute"
                    onToggled: root.drawerMuted = checked
                }
                UiIconTile {
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "bell"
                    active: root.drawerMuted
                }
            }
            UiLevelRow {
                width: parent.width
                value: root.drawerLevel
                muted: root.drawerMuted
                iconName: AudioLogic.iconName(false, root.drawerMuted, root.drawerLevel)
                iconLabel: root.drawerMuted ? "Unmute output" : "Mute output"
                accessibleName: "Output volume"
                onMoved: value => root.drawerLevel = value
                onIconClicked: root.drawerMuted = !root.drawerMuted
            }
            UiCard {
                width: parent.width
                Repeater {
                    model: ["Left", "Center", "Right"]
                    delegate: UiLevelRow {
                        required property string modelData
                        required property int index
                        width: parent.width
                        label: modelData
                        accessibleName: modelData + " display brightness"
                        value: root.drawerDisplays[index]
                        onMoved: value => {
                            const next = root.drawerDisplays.slice();
                            next[index] = value;
                            root.drawerDisplays = next;
                        }
                    }
                }
            }
            Grid {
                width: parent.width
                columns: 2
                spacing: UiMetrics.rowGap
                UiStatusRow {
                    width: (parent.width - parent.spacing) / 2
                    checkable: true
                    title: "Keep awake"
                    detail: checked ? "On" : "Off"
                    iconName: "keep-awake"
                }
                UiStatusRow {
                    width: (parent.width - parent.spacing) / 2
                    checkable: true
                    title: "Airplane mode"
                    detail: checked ? "On" : "Off"
                    iconName: "airplane"
                }
            }
            UiSegmented {
                width: parent.width
                currentIndex: 1
                Accessible.name: "Power mode"
                model: [
                    {
                        label: "Saver",
                        value: "power-saver",
                        icon: "power-saver"
                    },
                    {
                        label: "Balanced",
                        value: "balanced",
                        icon: "power-balanced"
                    },
                    {
                        label: "Performance",
                        value: "performance",
                        icon: "power-performance"
                    }
                ]
            }
            UiLevelGraph {
                width: parent.width
                timeFrom: 0
                timeTo: 24
                accessibleName: "Battery level over the last 24 hours"
                points: root.drawerHistory ? root.drawerCharge.map(sample => ({
                            t: sample[0],
                            v: sample[1]
                        })) : []
                bands: [
                    {
                        from: 1,
                        to: 10
                    },
                    {
                        from: 15,
                        to: 16.5
                    }
                ]
                labels: ["10 PM", "4 AM", "10 AM", "4 PM", "Now"]
            }
            UiButton {
                text: root.drawerHistory ? "Clear history" : "Load history"
                variant: "quiet"
                onClicked: root.drawerHistory = !root.drawerHistory
            }
            UiExclusiveGroup {
                id: drawerDevices
            }
            UiDisclosureRow {
                width: parent.width
                group: drawerDevices
                title: "WH-1000XM4"
                detail: "Connected"
                iconName: "headphones"
                trailingIcon: "battery-80"
                trailing: "80%"
                Row {
                    spacing: UiMetrics.gap
                    UiButton {
                        text: "Disconnect"
                    }
                    UiButton {
                        text: "Forget"
                        variant: "quiet"
                    }
                }
            }
            UiDisclosureRow {
                width: parent.width
                group: drawerDevices
                title: "Studio"
                detail: "Secured"
                iconName: "wifi-fair"
                trailingIcon: "lock"
                UiField {
                    width: parent.width
                    password: true
                    placeholderText: "Password"
                    Accessible.name: "Studio password"
                }
                UiButton {
                    text: "Connect"
                    variant: "primary"
                }
            }
            UiSectionTitle {
                width: parent.width
                title: "Icons"
                meta: root.coveredIcons + " of " + root.iconNames.length + " in font"
            }
            UiText {
                width: parent.width
                variant: "detail"
                text: FontCatalog.error || "Every icon the shell draws, in each indicator state. Switching fonts changes the shell live. A dot marks an icon the font lacks, which uses the built-in drawing."
            }
            Row {
                width: parent.width
                spacing: UiMetrics.gap
                UiIconButton {
                    id: previousFont
                    iconName: "chevron"
                    rotation: 180
                    variant: "quiet"
                    available: FontCatalog.families.length > 1
                    accessibleLabel: "Previous icon font"
                    onClicked: root.stepIconFont(-1)
                }
                UiSelect {
                    width: parent.width - 2 * (previousFont.width + parent.spacing)
                    anchors.verticalCenter: parent.verticalCenter
                    model: FontCatalog.families
                    currentIndex: FontCatalog.families.indexOf(UiPalette.iconFontFamily)
                    enabled: FontCatalog.families.length > 0
                    Accessible.name: "Icon font"
                    onActivated: index => Config.setValue("palette.iconFontFamily", FontCatalog.families[index])
                }
                UiIconButton {
                    iconName: "chevron"
                    variant: "quiet"
                    available: FontCatalog.families.length > 1
                    accessibleLabel: "Next icon font"
                    onClicked: root.stepIconFont(1)
                }
            }
            Repeater {
                model: root.iconGroups
                delegate: Column {
                    id: iconGroup
                    required property var modelData
                    width: examples.width
                    spacing: UiMetrics.rowGap
                    UiText {
                        variant: "section"
                        text: iconGroup.modelData.title
                    }
                    Flow {
                        width: parent.width
                        spacing: UiMetrics.gap
                        Repeater {
                            model: iconGroup.modelData.states
                            delegate: IconTile {
                                required property var modelData
                                width: Math.floor((examples.width - 3 * UiMetrics.gap) / 4)
                                iconName: modelData.icon
                                label: modelData.label
                                dimmed: modelData.dimmed
                                attention: modelData.low ?? false
                            }
                        }
                    }
                }
            }
        }
    }
}
