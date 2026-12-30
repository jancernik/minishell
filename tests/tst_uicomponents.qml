pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Layouts
import QtTest
import qs.services
import qs.theme
import "../ui/components" as UI
import "../ui/components/ColorFormat.js" as ColorFormat

TestCase {
    id: testCase
    name: "UiComponents"
    when: windowShown

    property int taps: 0

    Window {
        id: cardWindow
        width: 400
        height: 400
        visible: true
    }

    Item {
        id: scene
        width: 400
        height: 400

        UI.UiTonalFill {
            id: tone
            width: 100
            height: 40
        }
        UI.UiButton {
            id: button
            y: 50
            text: "Connect"
            onClicked: testCase.taps++
        }
        UI.UiSwitch {
            id: toggle
            y: 100
            text: "Wi-Fi"
        }
        Controls.ButtonGroup {
            id: group
        }
        UI.UiSelectRow {
            id: first
            y: 170
            text: "Speakers"
            checked: true
            Controls.ButtonGroup.group: group
        }
        UI.UiSelectRow {
            id: second
            y: 240
            text: "Headphones"
            Controls.ButtonGroup.group: group
        }
        UI.UiIcon {
            id: icon
            x: 330
            y: 50
            name: "wifi"
        }
        UI.UiSelect {
            id: fontPicker
            x: 10
            y: 330
            width: 250
            model: ["NotoSans Nerd Font Propo", "JetBrainsMono Nerd Font Mono"]
        }
    }

    Component {
        id: fallbackIconComponent
        UI.UiIcon {
            iconSize: 24
            name: "wifi"
            fontFamily: "Missing Nerd Font"
        }
    }

    Component {
        id: paintSpyComponent
        SignalSpy {}
    }

    Component {
        id: cardComponent
        UI.UiNotificationCard {
            width: 300
            summary: "Saved"
            age: "now"
            body: "A longer message about the saved image that wraps over more than two lines in a narrow card, so it is clamped until the card is expanded."
        }
    }

    Component {
        id: messageComponent
        UI.UiStateMessage {
            width: 280
            title: "Not connected"
            detail: "Check the device and retry."
        }
    }

    Component {
        id: statusComponent
        UI.UiStatusRow {
            width: 280
            title: "Studio 5G"
            detail: "Connected"
            iconName: "wifi"
            selected: true
        }
    }

    property real lastMoved: -1
    property int iconClicks: 0

    Component {
        id: levelComponent
        UI.UiLevelRow {
            width: 300
            value: 40
            iconName: "volume"
            iconLabel: "Mute output"
            accessibleName: "Output volume"
            onMoved: value => testCase.lastMoved = value
            onIconClicked: testCase.iconClicks++
        }
    }

    UI.UiExclusiveGroup {
        id: disclosureGroup
    }

    Component {
        id: disclosureComponent
        UI.UiDisclosureRow {
            width: 300
            title: "WH-1000XM4"
            detail: "Connected"
            iconName: "headphones"
            UI.UiButton {
                text: "Disconnect"
            }
        }
    }

    Component {
        id: toggleRowComponent
        UI.UiStatusRow {
            width: 180
            title: "Keep awake"
            detail: "Off"
            iconName: "bell"
            checkable: true
        }
    }

    Component {
        id: iconSegmentsComponent
        UI.UiSegmented {
            width: 300
            model: [
                {
                    label: "Saver",
                    value: "power-saver",
                    icon: "battery-40"
                },
                "Balanced"]
        }
    }

    Component {
        id: drawerPageComponent
        UI.UiDrawerPage {
            width: 380
            maximumHeight: 600
            header: UI.UiSectionTitle {
                width: parent.width
                heading: true
                title: "Bluetooth"
            }
            Repeater {
                model: 3
                delegate: UI.UiStatusRow {
                    width: parent.width
                    title: "Device"
                }
            }
        }
    }

    Component {
        id: graphComponent
        UI.UiLevelGraph {
            width: 300
            timeFrom: 0
            timeTo: 24
            labels: ["10 PM", "4 AM", "10 AM", "4 PM", "Now"]
        }
    }

    Component {
        id: viewStackComponent
        UI.UiViewStack {
            width: 200
            UI.UiStackPage {
                Rectangle {
                    width: 10
                    height: 40
                }
            }
            UI.UiStackPage {
                Rectangle {
                    width: 10
                    height: 90
                }
            }
        }
    }

    Component {
        id: sectionTitleComponent
        UI.UiSectionTitle {
            width: 280
            title: "Bluetooth"
        }
    }

    Component {
        id: selectRowComponent
        UI.UiSelectRow {
            width: 280
            text: "Studio Headphones"
            detail: "Default output"
            iconName: "headphones"
            checked: true
        }
    }

    Component {
        id: selectComponent
        UI.UiSelect {
            width: 240
            model: ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]
        }
    }

    Component {
        id: switchComponent
        UI.UiSwitch {
            text: "Motion"
        }
    }

    Component {
        id: progressComponent
        UI.UiProgress {
            width: 200
            height: 8
            indeterminate: true
        }
    }

    Component {
        id: slimProgressComponent
        UI.UiProgress {
            slim: true
        }
    }

    Component {
        id: fieldComponent
        UI.UiField {
            width: 240
            placeholderText: "Network password"
        }
    }

    Component {
        id: sliderComponent
        UI.UiSlider {
            width: 220
        }
    }

    Component {
        id: buttonComponent
        UI.UiButton {
            text: "Connect"
        }
    }

    property var editedValues: []
    property int resetCount: 0
    property int clearedCount: 0
    property int activatedIndex: -1

    Component {
        id: settingsButtonComponent
        UI.UiButton {
            text: "Neutral"
            tokens: SettingsPalette
        }
    }

    Component {
        id: settingsTextComponent
        UI.UiText {
            text: "Neutral"
            variant: "detail"
            tokens: SettingsPalette
        }
    }

    Component {
        id: cardComponent3
        UI.UiCard {
            width: 280
            Rectangle {
                width: parent.width
                height: 40
                color: "transparent"
            }
            Rectangle {
                width: parent.width
                height: 40
                color: "transparent"
            }
            Rectangle {
                width: parent.width
                height: 40
                color: "transparent"
            }
        }
    }

    Component {
        id: repeatedCardComponent
        UI.UiCard {
            width: 280
            Repeater {
                model: 3
                delegate: Rectangle {
                    width: 280
                    height: 40
                    color: "transparent"
                }
            }
        }
    }

    Component {
        id: controlShapesComponent
        Column {
            width: 300
            UI.UiSelect {
                width: 200
                model: ["One", "Two"]
            }
            UI.UiSegmented {
                width: 200
                model: ["One", "Two"]
            }
            UI.UiField {
                width: 200
                compact: true
            }
            UI.UiNumberField {
                width: 84
            }
            UI.UiColorButton {
                color: "#336699"
            }
        }
    }

    Component {
        id: scrollComponent
        Flickable {
            width: 200
            height: 200
            contentHeight: 100
            Controls.ScrollBar.vertical: UI.UiScrollBar {}
        }
    }

    Component {
        id: controlRowComponent
        UI.UiControlRow {
            width: 320
            title: "Size"
            onResetRequested: testCase.resetCount++
            UI.UiSwitch {
                text: "Size"
            }
        }
    }

    Component {
        id: numberComponent
        UI.UiNumberField {
            width: 90
            from: 10
            to: 28
            value: 15
            suffix: "px"
        }
    }

    Component {
        id: percentComponent
        UI.UiNumberField {
            width: 90
            from: 0
            to: 1
            stepSize: 0.05
            displayScale: 100
            value: 0.2
            suffix: "%"
        }
    }

    Component {
        id: segmentedComponent
        UI.UiSegmented {
            width: 240
            model: ["24 hour",
                {
                    label: "12 hour",
                    value: "12-hour"
                }
            ]
            onActivated: index => testCase.activatedIndex = index
        }
    }

    Component {
        id: clearableComponent
        UI.UiField {
            width: 240
            clearable: true
            leadingIcon: "search"
            onCleared: testCase.clearedCount++
        }
    }

    Component {
        id: colorButtonComponent
        UI.UiColorButton {
            text: "Accent"
            color: "#80ff0000"
        }
    }

    Component {
        id: pickerComponent
        UI.UiColorPicker {
            onEdited: value => testCase.editedValues = testCase.editedValues.concat([value])
        }
    }

    Component {
        id: tallWindowComponent
        Window {
            width: 400
            height: 800
            visible: true
        }
    }

    Component {
        id: fixedRowComponent
        UI.UiControlRow {
            width: 352
            title: "Format"
            controlWidth: 150
            UI.UiSegmented {
                Layout.fillWidth: true
                model: ["24 hour", "12 hour"]
            }
        }
    }

    Component {
        id: popoverComponent
        UI.UiPopover {
            width: 160
            contentItem: Item {
                implicitWidth: 136
                implicitHeight: 120
            }
        }
    }

    Component {
        id: anchorComponent
        Rectangle {
            width: 60
            height: 30
            color: "transparent"
        }
    }

    function cleanup() {
        UiPalette.gradientEnabled = true;
        UiPalette.restStart = "#1d1d1d";
        tone.selected = false;
        tone.hovered = false;
        button.busy = false;
        button.available = true;
        button.variant = "normal";
        toggle.checked = false;
        first.checked = true;
        icon.fontFamily = UiPalette.iconFontFamily;
        UiMetrics.radius = 8;
        Theme.liquidMotionDuration = 0;
        Config.applyingValues = false;
    }

    function test_tonalFillFollowsStateAndGradientSetting() {
        verify(tone.gradientShown);
        compare(tone.color, UiPalette.restStart);
        tone.hovered = true;
        compare(tone.color, UiPalette.hoverStart);
        tone.selected = true;
        compare(tone.color, UiPalette.selectedStart);
        UiPalette.gradientEnabled = false;
        verify(!tone.gradientShown);
        UiPalette.restStart = "#606060";
        tone.selected = false;
        tone.hovered = false;
        compare(tone.color, Qt.color("#606060"));
    }

    function test_buttonTapsWithSpaceUnlessBusyOrUnavailable() {
        const original = testCase.taps;
        button.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(testCase.taps, original + 1);
        button.busy = true;
        compare(button.enabled, false);
        keyClick(Qt.Key_Space);
        compare(testCase.taps, original + 1);
        button.busy = false;
        button.available = false;
        compare(button.enabled, false);
    }

    function test_rowsShareOneLayoutAndFollowTheRadius() {
        const status = createTemporaryObject(statusComponent, cardWindow.contentItem);
        const select = createTemporaryObject(selectRowComponent, cardWindow.contentItem);
        verify(status !== null && select !== null);
        const statusTile = findChild(status, "row-icon-tile");
        const selectTile = findChild(select, "row-icon-tile");
        const statusCheck = findChild(status, "row-selection");
        const selectCheck = findChild(select, "row-selection");
        tryVerify(() => statusTile.width > 0 && selectTile.width > 0);
        compare(statusTile.width, selectTile.width);
        compare(statusTile.x, selectTile.x);
        compare(statusCheck.name, "check");
        compare(selectCheck.name, "check");
        compare(statusCheck.visible, true);
        compare(selectCheck.visible, true);
        compare(button.height, UiMetrics.minimumTarget);
        compare(button.background.height, UiMetrics.buttonVisualHeight);
        compare(button.width >= UiMetrics.minimumTarget, true);

        UiMetrics.radius = 12;
        compare(tone.radius, 12);
        compare((button.background as Rectangle).radius, 12);
        compare(status.background.radius, 12);
        compare(select.background.radius, 12);
        compare(statusTile.radius, 10);
        compare(selectTile.radius, 10);
    }

    function test_checkAndTrailingItemReplaceTrailingText() {
        const row = createTemporaryObject(statusComponent, cardWindow.contentItem);
        verify(row !== null);
        const check = findChild(row, "row-selection");
        const label = findChild(row, "row-trailing");
        const icon = findChild(row, "row-trailing-icon");
        const item = findChild(row, "row-trailing-item");
        row.trailing = "80%";
        row.trailingIcon = "battery-80";
        compare(check.visible, true);
        compare(label.visible, false);

        row.selected = false;
        compare(check.visible, false);
        compare(label.visible, true);
        compare(icon.visible, true);
        row.trailing = "";
        compare(label.visible, true);
        compare(icon.visible, true);

        row.trailingItem = Qt.createComponent("../ui/components/UiProgress.qml");
        compare(item.active, true);
        compare(label.visible, false);
        tryVerify(() => item.item !== null && item.item.width > 0);
        row.trailingItem = null;
        compare(item.active, false);
        compare(label.visible, true);
    }

    function test_headingTitlesGrowAndActiveTilesInvert() {
        const title = createTemporaryObject(sectionTitleComponent, cardWindow.contentItem);
        verify(title !== null);
        compare(title.height, UiMetrics.sectionTitleHeight);
        title.heading = true;
        compare(title.height, UiMetrics.minimumTarget);

        const row = createTemporaryObject(statusComponent, cardWindow.contentItem);
        const tile = findChild(row, "row-icon-tile");
        compare(tile.color, UiPalette.raised);
        tile.active = true;
        compare(tile.color, UiPalette.action);
        compare(tile.iconColor, UiPalette.inverse);
    }

    function test_checkedButtonUsesHoverFill() {
        button.checkable = true;
        compare((button.background as Rectangle).color, UiPalette.raised);
        button.checked = true;
        compare((button.background as Rectangle).color, UiPalette.hover);
        button.checked = false;
        button.checkable = false;
    }

    function test_levelRowKeepsValueWidthAndDimsWhileMuted() {
        const level = createTemporaryObject(levelComponent, cardWindow.contentItem);
        verify(level !== null);
        const slider = findChild(level, "level-slider");
        const value = findChild(level, "level-value");
        const icon = findChild(level, "level-icon");
        compare(findChild(level, "level-label").visible, false);
        compare(value.text, "40%");
        const width = value.width;

        level.value = 100;
        compare(value.text, "100%");
        compare(value.width, width);
        level.value = 0;
        compare(value.width, width);

        mouseClick(slider, slider.width - slider.rightPadding - 2, slider.height / 2);
        verify(testCase.lastMoved > 90);
        compare(level.value, 0);

        compare(slider.opacity, 1);
        level.muted = true;
        compare(icon.checked, true);
        compare(slider.opacity, UiMetrics.disabledOpacity);
        mouseClick(icon);
        compare(testCase.iconClicks, 1);
    }

    function test_disclosureRowOpensAndGroups() {
        const first = createTemporaryObject(disclosureComponent, cardWindow.contentItem);
        const second = createTemporaryObject(disclosureComponent, cardWindow.contentItem, {
            y: 140
        });
        verify(first !== null && second !== null);
        const content = findChild(first, "disclosure-content");
        const header = findChild(first, "disclosure-header");
        const closedHeight = first.height;
        compare(content.visible, false);

        mouseClick(header);
        compare(first.expanded, true);
        compare(content.visible, true);
        verify(first.height > closedHeight);
        mouseClick(header);
        compare(first.expanded, false);
        compare(first.height, closedHeight);

        first.group = disclosureGroup;
        second.group = disclosureGroup;
        first.toggle();
        compare(first.open, true);
        second.toggle();
        compare(first.open, false);
        compare(second.open, true);
        second.toggle();
        compare(disclosureGroup.current, null);
    }

    function test_toggleRowShowsOnStateWithoutCheck() {
        const row = createTemporaryObject(toggleRowComponent, cardWindow.contentItem);
        verify(row !== null);
        const tile = findChild(row, "row-icon-tile");
        const check = findChild(row, "row-selection");
        compare(row.background.selected, false);
        compare(tile.active, false);
        mouseClick(row);
        compare(row.checked, true);
        compare(row.background.selected, true);
        compare(tile.active, true);
        compare(check.visible, false);
        mouseClick(row);
        compare(row.checked, false);
        compare(tile.active, false);
    }

    function test_segmentsDrawIconsOnlyWhereGiven() {
        const segments = createTemporaryObject(iconSegmentsComponent, cardWindow.contentItem);
        verify(segments !== null);
        compare(segments.iconAt(0), "battery-40");
        compare(segments.iconAt(1), "");
        const icons = [];
        const collect = item => {
            if (item.objectName === "segment-icon")
                icons.push(item);
            for (let i = 0; i < item.children.length; ++i)
                collect(item.children[i]);
        };
        collect(segments);
        compare(icons.length, 2);
        compare(icons.filter(icon => icon.visible).length, 1);
    }

    function test_drawerPageScrollsPastMaximum() {
        const page = createTemporaryObject(drawerPageComponent, cardWindow.contentItem);
        verify(page !== null);
        page.height = Qt.binding(() => page.implicitHeight);
        const bar = findChild(page, "drawer-page-scrollbar");
        verify(page.implicitHeight < page.maximumHeight);
        compare(page.scrolling, false);
        const scroll = findChild(page, "drawer-page-scroll");
        verify(!scroll.clip && !scroll.contentItem.clip);
        compare(bar.visible, false);
        // The last child ends one padding above the page's bottom edge.
        const rows = findChild(page, "drawer-page-scroll").contentChildren[0].children.filter(child => child.title === "Device");
        const last = rows[rows.length - 1];
        compare(last.mapToItem(page, 0, last.height).y, page.height - page.bottomPadding);

        page.maximumHeight = 160;
        compare(page.implicitHeight, 160);
        tryCompare(page, "scrolling", true);
        verify(scroll.clip && scroll.contentItem.clip);
        // Shown only once the overflow persists.
        compare(bar.visible, false);
        tryCompare(bar, "visible", true, 500);
    }

    function test_switchAndRadioRespondToKeys() {
        toggle.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(toggle.checked, true);
        first.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Down);
        compare(second.checked, true);
        compare(first.checked, false);
    }

    function test_cardsResize() {
        const card = createTemporaryObject(cardComponent, cardWindow.contentItem);
        const message = createTemporaryObject(messageComponent, cardWindow.contentItem);
        verify(card !== null && message !== null);
        verify(card.height > 0 && message.height > 0);
        const collapsed = card.height;
        card.expanded = true;
        tryVerify(() => card.height > collapsed, 300);
    }

    function test_fontPickerPopupListsItsModel() {
        fontPicker.popup.open();
        tryCompare(fontPicker.popup, "visible", true);
        compare(fontPicker.delegateModel.count, 2);
        fontPicker.popup.close();
    }

    function test_selectPopupScrollsAndFollowsKeys() {
        const picker = createTemporaryObject(selectComponent, cardWindow.contentItem);
        verify(picker !== null);
        mouseClick(picker, picker.width / 2, picker.height / 2);
        tryCompare(picker.popup, "visible", true);
        mouseClick(picker, picker.width - 16, picker.height / 2);
        tryCompare(picker.popup, "visible", false);
        mouseClick(picker, picker.width / 2, picker.height / 2);
        tryCompare(picker.popup, "visible", true);
        mouseClick(cardWindow.contentItem, 350, 350);
        tryCompare(picker.popup, "visible", false);
        mouseClick(picker, picker.width / 2, picker.height / 2);
        tryCompare(picker.popup, "visible", true);
        const list = findChild(picker.popup, "select-options");
        const bar = findChild(picker.popup, "select-scrollbar");
        tryCompare(list, "count", 10);
        verify(list.contentHeight > list.height);
        compare(bar.width, 8);
        compare(bar.contentItem.width, 8);
        compare(bar.visible, true);
        compare(list.width, picker.popup.contentItem.width - 12);
        compare(bar.x, list.x + list.width + 4);
        tryVerify(() => list.itemAtIndex(1) !== null, 500);
        const firstOption = list.itemAtIndex(0);
        const secondOption = list.itemAtIndex(1);
        compare(secondOption.width, list.width);
        compare(secondOption.y - firstOption.y, firstOption.height + list.spacing);
        compare(firstOption.background.radius, UiMetrics.iconRadius);
        mouseMove(secondOption, secondOption.width / 2, secondOption.height / 2);
        tryVerify(() => secondOption.hovered, 300);
        compare(secondOption.background.color, picker.tokens.hover);
        tryCompare(firstOption.background, "color", Qt.rgba(0, 0, 0, 0));
        const check = findChild(firstOption, "select-option-check");
        compare(check.visible, true);
        verify(check.mapToItem(picker.popup.contentItem, 0, 0).x + check.width <= bar.x - 4);
        mouseClick(secondOption, secondOption.width / 2, secondOption.height / 2);
        compare(picker.currentIndex, 1);
        tryCompare(picker.popup, "visible", false);

        const shortPicker = createTemporaryObject(selectComponent, cardWindow.contentItem, {
            model: ["One", "Two"]
        });
        shortPicker.popup.open();
        tryCompare(shortPicker.popup, "visible", true);
        const shortList = findChild(shortPicker.popup, "select-options");
        const shortBar = findChild(shortPicker.popup, "select-scrollbar");
        tryCompare(shortList, "count", 2);
        compare(shortBar.visible, false);
        compare(shortList.width, shortPicker.popup.contentItem.width);
        shortPicker.popup.close();

        fontPicker.currentIndex = 0;
        fontPicker.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Down);
        compare(fontPicker.currentIndex, 1);
    }

    function test_controlsShowPointerCursorsAndFocusRings() {
        compare(findChild(button, "cursor-handler").cursorShape, Qt.PointingHandCursor);
        cardWindow.requestActivate();
        wait(100);
        const probe = createTemporaryObject(buttonComponent, cardWindow.contentItem);
        verify(probe !== null);
        const buttonRing = findChild(probe, "focus-ring");
        const buttonCursor = findChild(probe, "cursor-handler");
        verify(buttonRing !== null && buttonCursor !== null);
        compare(buttonCursor.cursorShape, Qt.PointingHandCursor);
        probe.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(buttonRing, "visible", true);
        probe.available = false;
        compare(buttonCursor.enabled, false);

        const motion = createTemporaryObject(switchComponent, cardWindow.contentItem);
        verify(motion !== null);
        motion.checked = true;
        motion.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(findChild(motion, "focus-ring"), "visible", true);

        const slider = createTemporaryObject(sliderComponent, cardWindow.contentItem);
        verify(slider !== null);
        slider.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(findChild(slider, "focus-ring"), "visible", true);

        const field = createTemporaryObject(fieldComponent, cardWindow.contentItem);
        verify(field !== null);
        compare(findChild(field, "focus-ring").visible, false);
        field.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(findChild(field, "focus-ring"), "visible", true);
        compare(field.cursorVisible, true);
        field.errorText = "Enter at least 8 characters";
        compare(findChild(field, "focus-ring").visible, true);

        const picker = createTemporaryObject(selectComponent, cardWindow.contentItem);
        verify(picker !== null);
        picker.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(findChild(picker, "focus-ring"), "visible", true);
        picker.popup.open();
        tryCompare(picker.popup, "visible", true);
        const list = findChild(picker.popup, "select-options");
        tryVerify(() => list.itemAtIndex(0) !== null, 500);
        const optionRing = findChild(list.itemAtIndex(0), "focus-ring");
        const optionCursor = findChild(list.itemAtIndex(0), "cursor-handler");
        verify(optionRing !== null && optionCursor !== null);
        compare(optionCursor.cursorShape, Qt.PointingHandCursor);
        compare(optionRing.visible, false);
        picker.popup.close();

        const progress = createTemporaryObject(progressComponent, cardWindow.contentItem);
        verify(progress !== null);
        compare(findChild(progress, "focus-ring") === null, true);
        compare(findChild(progress, "cursor-handler") === null, true);

        // Card-window activation above redirects key delivery, so hand it back.
        const testWindow = button.Window.window;
        if (testWindow) {
            testWindow.requestActivate();
            wait(150);
        }
    }

    function test_slimProgressUsesSharedHeight() {
        const progress = createTemporaryObject(slimProgressComponent, cardWindow.contentItem);
        verify(progress !== null);
        compare(progress.implicitHeight, 5);
        compare(progress.height, 5);
    }

    function test_motionFollowsDurationAndSkipsConfigChanges() {
        const motionSwitch = createTemporaryObject(switchComponent, cardWindow.contentItem);
        const progress = createTemporaryObject(progressComponent, cardWindow.contentItem);
        verify(motionSwitch !== null && progress !== null);
        const knob = motionSwitch.indicator.children.find(child => child.objectName !== "focus-ring");
        Theme.liquidMotionDuration = 380;
        motionSwitch.checked = true;
        tryVerify(() => knob.x > 5 && knob.x < 22, 200);
        tryCompare(knob, "x", 22, 500);
        tryVerify(() => progress.motionPosition > 0.85, 1800);
        const peak = progress.motionPosition;
        wait(620);
        verify(progress.motionPosition < peak - 0.1);

        Theme.liquidMotionDuration = 0;
        motionSwitch.checked = false;
        compare(knob.x, 5);
        compare(progress.animate, false);
        compare(progress.children[0].children[0].x, 66);
        Theme.liquidMotionDuration = 380;
        Config.applyingValues = true;
        motionSwitch.checked = true;
        compare(knob.x, 22);
        compare(progress.animate, false);
    }

    function test_selectionAndErrorsMoveSmoothly() {
        const segments = createTemporaryObject(segmentedComponent, cardWindow.contentItem);
        const field = createTemporaryObject(fieldComponent, cardWindow.contentItem);
        verify(segments !== null && field !== null);
        const pill = findChild(segments, "segment-indicator");
        const start = pill.x;
        Theme.liquidMotionDuration = 380;

        segments.select(1);
        const target = start + segments.segmentWidth + segments.inset;
        tryVerify(() => pill.x > start && pill.x < target, 200);
        tryCompare(pill, "x", target, 800);

        const closedHeight = field.height;
        field.errorText = "Enter at least 8 characters";
        tryVerify(() => field.height > closedHeight && field.height < closedHeight + field.messageTarget, 200);
        tryCompare(field, "messageSpace", field.messageTarget, 800);
        field.errorText = "";
        compare(findChild(field, "field-error").text, "Enter at least 8 characters");
        tryCompare(field, "height", closedHeight, 800);
        Theme.liquidMotionDuration = 0;
    }

    function test_levelGraphShowsLineBandsAndLabels() {
        const graph = createTemporaryObject(graphComponent, cardWindow.contentItem);
        verify(graph !== null);
        const line = findChild(graph, "graph-line");
        const end = findChild(graph, "graph-end");
        compare(graph.hasLine, false);
        compare(line.opacity, 0);
        compare(end.visible, false);
        compare(graph.height, graph.plotHeight + 22);

        graph.points = [
            {
                t: 0,
                v: 40
            },
            {
                t: 12,
                v: 100
            },
            {
                t: 24,
                v: 64
            }
        ];
        graph.bands = [
            {
                from: 1,
                to: 10
            }
        ];
        compare(graph.hasLine, true);
        compare(line.opacity, 1);
        compare(end.visible, true);
        compare(end.x + end.width / 2, graph.width);
        compare(findChild(graph, "graph-band").width, Math.round(9 / 24 * graph.width * 1000) / 1000);

        graph.labels = [];
        compare(graph.height, graph.plotHeight);
    }

    function test_viewStackCrossfadesAndReverses() {
        const stack = createTemporaryObject(viewStackComponent, cardWindow.contentItem);
        verify(stack !== null);
        const first = stack.pages[0];
        const second = stack.pages[1];
        const firstShield = findChild(first, "stack-page-shield");
        const secondShield = findChild(second, "stack-page-shield");
        compare(stack.height, 40);
        compare(first.opacity, 1);
        compare(second.visible, false);
        compare(firstShield.visible, false);

        Theme.liquidMotionDuration = 380;
        stack.currentIndex = 1;
        compare(stack.height, 90);
        compare(firstShield.visible, true);
        compare(secondShield.visible, false);
        verify(first.enabled && second.enabled);
        tryVerify(() => second.opacity > 0.2 && second.opacity < 0.8, 300);
        const reversedFrom = second.opacity;
        stack.currentIndex = 0;
        // Reversing continues from the current opacities.
        verify(Math.abs(second.opacity - reversedFrom) < 0.2);
        tryCompare(first, "opacity", 1, 800);
        tryCompare(second, "visible", false, 800);
        Theme.liquidMotionDuration = 0;
    }

    function test_pointerCursorTakesNoButtons() {
        const status = createTemporaryObject(statusComponent, cardWindow.contentItem);
        const cursor = findChild(status, "cursor-handler");
        compare(cursor.cursorShape, Qt.PointingHandCursor);

        status.enabled = false;
        compare(cursor.enabled, false);
    }

    function test_levelRowFirstDragDoesNotJumpToZero() {
        const level = createTemporaryObject(levelComponent, cardWindow.contentItem);
        const slider = findChild(level, "level-slider");
        compare(slider.value, 40);
        const x = slider.leftPadding + slider.availableWidth * 0.6;
        mousePress(slider, x, slider.height / 2);
        verify(slider.value > 50);
        mouseRelease(slider, x, slider.height / 2);
        verify(slider.value > 50);
    }

    function test_dimmedControlsFlattenToOneSurface() {
        const slider = createTemporaryObject(sliderComponent, cardWindow.contentItem);
        const toggleSwitch = createTemporaryObject(switchComponent, cardWindow.contentItem);
        compare(slider.layer.enabled, false);
        slider.enabled = false;
        toggleSwitch.enabled = false;
        verify(slider.layer.enabled);
        verify(toggleSwitch.layer.enabled);
    }

    function test_iconFallsBackToDrawingWithoutGlyph() {
        compare(icon.fontGlyphAvailable, true);
        icon.fontFamily = "Missing Nerd Font";
        compare(icon.fontGlyphAvailable, false);
        compare(icon.children.length > 0, true);
    }

    function test_fallbackIconRepaintsOnNameAndColorChange() {
        const fallback = createTemporaryObject(fallbackIconComponent, cardWindow.contentItem);
        verify(fallback !== null && !fallback.fontGlyphAvailable);
        const canvas = fallback.children.find(child => typeof child.requestPaint === "function");
        verify(canvas !== undefined && canvas.visible);
        const spy = createTemporaryObject(paintSpyComponent, testCase, {
            target: canvas,
            signalName: "paint"
        });
        verify(spy !== null);
        canvas.requestPaint();
        tryVerify(() => spy.count > 0, 500);
        const original = canvas.toDataURL();
        wait(100);
        spy.clear();
        wait(100);
        compare(spy.count, 0);
        fallback.name = "wifi-off";
        tryVerify(() => spy.count > 0, 500);
        const disabled = canvas.toDataURL();
        verify(disabled !== original);
        wait(100);
        spy.clear();
        wait(100);
        compare(spy.count, 0);
        fallback.color = "#e3342f";
        tryVerify(() => spy.count > 0, 500);
        verify(canvas.toDataURL() !== disabled);
    }

    // The TestCase root is not visible under qmltestrunner, so pointer checks
    // use cardWindow and keyboard-only checks use the test scene.
    Component {
        id: textComponent

        UI.UiText {}
    }

    function test_textShowsMarkupLiterally() {
        const label = createTemporaryObject(textComponent, cardWindow.contentItem, {
            text: "<b>Cafe</b>"
        });
        const plain = createTemporaryObject(textComponent, cardWindow.contentItem, {
            text: "Cafe"
        });
        verify(label.implicitWidth > plain.implicitWidth + 20);
    }

    function test_colorTextNormalizes() {
        compare(ColorFormat.normalize(" #0F8 "), "#00ff88");
        compare(ColorFormat.normalize("112233"), "#112233");
        compare(ColorFormat.normalize("#80A0B0C0"), "#80a0b0c0");
        compare(ColorFormat.normalize("#00ff1122"), "#00ff1122");
        compare(ColorFormat.normalize("#ffA0B0C0"), "#a0b0c0");
        for (const text of ["", "#", "#12", "#1234", "#1122334", "#112233445", "#gg0000", "red"])
            compare(ColorFormat.normalize(text), "", text);
        compare(ColorFormat.format(Qt.rgba(1, 0, 0.5, 1)), "#ff0080");
        compare(ColorFormat.format(Qt.rgba(1, 0, 0.5, 0.5)), "#80ff0080");
    }

    function test_tokensScopeColors() {
        const neutral = createTemporaryObject(settingsButtonComponent, cardWindow.contentItem);
        const label = createTemporaryObject(settingsTextComponent, cardWindow.contentItem);
        verify(neutral !== null && label !== null);
        compare(neutral.background.color, SettingsPalette.raised);
        compare(neutral.contentItem.color, SettingsPalette.foreground);
        compare(label.color, SettingsPalette.muted);
        verify(!Qt.colorEqual(SettingsPalette.raised, UiPalette.raised));
    }

    function test_quietFillShowsOnHoverAndDangerIsFlat() {
        tone.quiet = true;
        verify(!tone.gradientShown);
        compare(tone.color, Qt.rgba(0, 0, 0, 0));
        tone.hovered = true;
        compare(tone.color, UiPalette.hoverStart);
        verify(tone.gradientShown);
        tone.quiet = false;
        tone.danger = true;
        verify(!tone.gradientShown);
        compare(tone.color, UiPalette.dangerHover);
        tone.hovered = false;
        compare(tone.color, UiPalette.dangerFill);
        tone.danger = false;
    }

    function test_cardDividerSkipsRepeater() {
        const card = createTemporaryObject(repeatedCardComponent, cardWindow.contentItem);
        verify(card !== null);
        const dividers = () => card.children.filter(child => child.objectName === "card-divider");
        tryCompare(card, "height", 120);
        tryVerify(() => dividers().length === 2);
        compare(dividers()[0].y, 40);
        compare(dividers()[1].y, 80);
    }

    function test_rowControlsShareOneShape() {
        const column = createTemporaryObject(controlShapesComponent, cardWindow.contentItem);
        verify(column !== null);
        for (const control of column.children) {
            compare(control.height, UiMetrics.minimumTarget);
            compare(control.background?.height ?? UiMetrics.buttonVisualHeight, UiMetrics.buttonVisualHeight);
        }
        const field = column.children[2];
        compare(field.background.color, field.tokens.raised);
        compare(field.background.y, (field.height - UiMetrics.buttonVisualHeight) / 2);
    }

    function test_scrollBarHiddenWhenContentFits() {
        const flick = createTemporaryObject(scrollComponent, cardWindow.contentItem);
        verify(flick !== null);
        const bar = flick.Controls.ScrollBar.vertical;
        tryVerify(() => bar.size === 1);
        verify(!bar.contentItem.visible);
        flick.contentHeight = 600;
        tryVerify(() => bar.contentItem.visible);
    }

    function test_cardDividersFollowVisibility() {
        const card = createTemporaryObject(cardComponent3, cardWindow.contentItem);
        verify(card !== null);
        const dividers = () => card.children.filter(child => child.objectName === "card-divider");
        tryCompare(card, "height", 120);
        tryVerify(() => dividers().length === 2);
        compare(dividers()[0].y, 40);
        compare(dividers()[1].y, 80);
        const rows = card.children.find(child => child instanceof Column).children;
        rows[1].visible = false;
        tryVerify(() => dividers().length === 1);
        tryCompare(dividers()[0], "y", 40);
    }

    function test_resetButtonShowsWhileModified() {
        const row = createTemporaryObject(controlRowComponent, cardWindow.contentItem);
        verify(row !== null);
        const reset = findChild(row, "row-reset");
        compare(reset.visible, false);
        compare(row.height, UiMetrics.rowMinHeight);
        row.modified = true;
        compare(reset.visible, true);
        const before = testCase.resetCount;
        mouseClick(reset, reset.width / 2, reset.height / 2);
        compare(testCase.resetCount, before + 1);
        row.enabled = false;
        compare(findChild(row, "row-title").opacity, UiMetrics.disabledOpacity);
    }

    function test_numberFieldAppliesValidTextAndSteps() {
        const number = createTemporaryObject(numberComponent, scene);
        verify(number !== null);
        let modified = [];
        number.valueModified.connect(value => modified.push(value));
        compare(number.text, "15");
        compare(findChild(number, "field-suffix").text, "px");
        number.forceActiveFocus(Qt.TabFocusReason);
        number.selectAll();
        keyClick(Qt.Key_2);
        keyClick(Qt.Key_0);
        compare(number.value, 20);
        compare(number.errorText, "");
        keyClick(Qt.Key_0);
        compare(number.value, 20);
        verify(number.errorText !== "");
        keyClick(Qt.Key_Return);
        compare(number.text, "20");
        compare(number.errorText, "");
        keyClick(Qt.Key_Up);
        compare(number.value, 21);
        keyClick(Qt.Key_Up, Qt.ShiftModifier);
        compare(number.value, 28);
        keyClick(Qt.Key_Down, Qt.ShiftModifier);
        compare(number.value, 18);
        compare(modified, [20, 21, 28, 18]);
        number.selectAll();
        keyClick(Qt.Key_X);
        verify(number.errorText !== "");
        number.focus = false;
        compare(number.text, "18");
        compare(number.errorText, "");

        const percent = createTemporaryObject(percentComponent, scene);
        compare(percent.text, "20");
        percent.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Up);
        compare(percent.text, "25");
        verify(Math.abs(percent.value - 0.25) < 1e-9);
    }

    function segmentButtons(segmented) {
        const row = segmented.children.find(child => child instanceof Row);
        return row.children.filter(child => child.text !== undefined);
    }

    function test_segmentedSelectsByClickAndArrowKeys() {
        const segmented = createTemporaryObject(segmentedComponent, cardWindow.contentItem);
        verify(segmented !== null);
        compare(segmented.currentValue, "24 hour");
        const buttons = segmentButtons(segmented);
        compare(buttons.length, 2);
        mouseClick(buttons[1], buttons[1].width / 2, buttons[1].height / 2);
        compare(segmented.currentIndex, 1);
        compare(segmented.currentValue, "12-hour");
        compare(testCase.activatedIndex, 1);
        compare(findChild(buttons[0], "cursor-handler").cursorShape, Qt.PointingHandCursor);

        const keyed = createTemporaryObject(segmentedComponent, scene, {
            currentIndex: 1
        });
        const keyButtons = segmentButtons(keyed);
        keyButtons[1].forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Left);
        compare(keyed.currentIndex, 0);
        compare(keyButtons[0].activeFocus, true);
        compare(keyButtons[0].visualFocus, true);
        keyClick(Qt.Key_Left);
        compare(keyed.currentIndex, 0);
    }

    function test_segmentedHoverFollowsPointerThroughClicks() {
        const segmented = createTemporaryObject(segmentedComponent, cardWindow.contentItem);
        const buttons = segmentButtons(segmented);
        const fill = findChild(segmented, "segment-hover");
        mouseMove(buttons[0], buttons[0].width / 2, buttons[0].height / 2);
        tryCompare(segmented, "hoverIndex", 0);
        mouseMove(buttons[1], buttons[1].width / 2, buttons[1].height / 2);
        compare(segmented.hoverIndex, 1);
        mouseClick(buttons[1], buttons[1].width / 2, buttons[1].height / 2);
        compare(segmented.currentIndex, 1);
        compare(segmented.hoverIndex, 1);
        tryCompare(fill, "opacity", 1);
        compare(fill.x, buttons[1].mapToItem(segmented, 0, 0).x);
        mouseMove(segmented, segmented.width / 2, segmented.height + 40);
        tryCompare(segmented, "hoverIndex", -1);
        tryCompare(fill, "opacity", 0);
    }

    function test_clearButtonShowsWithTextAndEmptiesField() {
        const field = createTemporaryObject(clearableComponent, cardWindow.contentItem);
        verify(field !== null);
        const clear = findChild(field, "field-clear");
        compare(clear.visible, false);
        field.text = "radius";
        compare(clear.visible, true);
        tryVerify(() => clear.mapToItem(field, 0, 0).x + clear.width <= field.width);
        const before = testCase.clearedCount;
        mouseClick(clear, clear.width / 2, clear.height / 2);
        compare(field.text, "");
        compare(testCase.clearedCount, before + 1);
        compare(clear.visible, false);
        compare(field.leftPadding, 36);
    }

    function test_fieldErrorTakesDangerFillAndShowsMessage() {
        const field = createTemporaryObject(fieldComponent, cardWindow.contentItem);
        verify(field !== null);
        const message = findChild(field, "field-error");
        compare(message.visible, false);
        compare(field.height, UiMetrics.minimumTarget);
        compare(field.background.color, UiPalette.hover);

        field.errorText = "Enter at least 8 characters";
        compare(field.background.color, UiPalette.dangerFill);
        compare(message.visible, true);
        compare(field.background.height, UiMetrics.minimumTarget);
        verify(field.height > UiMetrics.minimumTarget);
        verify(message.y >= field.background.height);

        field.compact = true;
        compare(message.visible, false);
        compare(field.height, UiMetrics.minimumTarget);
        compare(field.background.color, UiPalette.dangerFill);

        field.errorText = "";
        compare(field.background.color, UiPalette.raised);
    }

    function test_controlRowErrorReplacesDetail() {
        const row = createTemporaryObject(controlRowComponent, cardWindow.contentItem);
        verify(row !== null);
        const error = findChild(row, "row-error");
        compare(error.visible, false);
        row.errorText = "Enter a value from 0 to 100";
        compare(error.visible, true);
        row.errorText = "";
        compare(error.visible, false);
    }

    function test_colorButtonShowsUppercaseHex() {
        const swatch = createTemporaryObject(colorButtonComponent, cardWindow.contentItem);
        verify(swatch !== null);
        compare(swatch.hex, "#80FF0000");
        compare(swatch.Accessible.name, "Accent, #80FF0000");
        swatch.color = "#00ff00";
        compare(swatch.hex, "#00FF00");
        verify(findChild(swatch, "focus-ring") !== null);
        compare(findChild(swatch, "cursor-handler").cursorShape, Qt.PointingHandCursor);
    }

    function test_colorPickerEmitsEveryEdit() {
        const anchor = createTemporaryObject(anchorComponent, cardWindow.contentItem, {
            x: 20,
            y: 20
        });
        const picker = createTemporaryObject(pickerComponent, cardWindow.contentItem);
        verify(anchor !== null && picker !== null);
        testCase.editedValues = [];
        picker.openFor(anchor, "#80ff0000", "Accent");
        tryCompare(picker, "opened", true);
        const hex = findChild(picker.contentItem, "picker-hex");
        const alphaField = findChild(picker.contentItem, "picker-alpha-field");
        compare(hex.text, "#80FF0000");
        compare(alphaField.text, "50");

        verify(picker.applyText("0f0"));
        compare(testCase.editedValues[testCase.editedValues.length - 1], "#00ff00");
        compare(hex.text, "#00FF00");
        compare(alphaField.text, "100");
        compare(picker.applyText("#12"), false);

        picker.saturation = 0;
        picker.brightness = 1;
        picker.alpha = 1;
        picker.applyHsva();
        compare(testCase.editedValues[testCase.editedValues.length - 1], "#ffffff");

        picker.close();
        tryCompare(picker, "visible", false);
    }

    function test_popoverFlipsNearBottom() {
        const low = createTemporaryObject(anchorComponent, cardWindow.contentItem, {
            x: 200,
            y: 330
        });
        const popover = createTemporaryObject(popoverComponent, cardWindow.contentItem, {
            anchorItem: low
        });
        popover.open();
        tryCompare(popover, "opened", true);
        compare(popover.flipped, true);
        compare(popover.y, -popover.height - popover.gap);
        compare(popover.x, low.width - popover.width);
        popover.close();
        tryCompare(popover, "visible", false);

        const high = createTemporaryObject(anchorComponent, cardWindow.contentItem, {
            x: 200,
            y: 10
        });
        popover.anchorItem = high;
        popover.open();
        tryCompare(popover, "opened", true);
        compare(popover.flipped, false);
        compare(popover.y, high.height + popover.gap);
        popover.close();
    }

    // Pointer focus needs cardWindow active. Key delivery goes back to the
    // test window afterwards.
    function activateCardWindow() {
        cardWindow.requestActivate();
        wait(100);
    }

    function restoreTestWindow() {
        const testWindow = button.Window.window;
        if (testWindow) {
            testWindow.requestActivate();
            wait(150);
        }
    }

    function test_textFieldRingOnlyForKeyboardFocus() {
        activateCardWindow();
        const field = createTemporaryObject(fieldComponent, cardWindow.contentItem);
        verify(field !== null);
        mouseClick(field, field.width / 2, field.height / 2);
        tryVerify(() => field.activeFocus, 500);
        compare(findChild(field, "focus-ring").visible, false);
        compare(field.cursorVisible, true);
        restoreTestWindow();
    }

    function test_controlRowKeepsGeometryWhenModified() {
        const row = createTemporaryObject(fixedRowComponent, cardWindow.contentItem);
        verify(row !== null);
        const segmented = row.control[0];
        tryVerify(() => segmented.width > 0);
        const before = segmented.mapToItem(row, 0, 0);
        const width = segmented.width;
        compare(width, 150);
        row.modified = true;
        wait(50);
        compare(segmented.width, width);
        compare(segmented.mapToItem(row, 0, 0).x, before.x);
        compare(row.height, UiMetrics.rowMinHeight);
    }

    function test_colorFieldRingOnlyForKeyboardFocus() {
        activateCardWindow();
        const anchor = createTemporaryObject(anchorComponent, cardWindow.contentItem, {
            x: 20,
            y: 20
        });
        const picker = createTemporaryObject(pickerComponent, cardWindow.contentItem);
        picker.openFor(anchor, "#df9540", "Accent");
        tryCompare(picker, "opened", true);
        const area = findChild(picker.contentItem, "picker-field");
        mouseClick(area, area.width / 2, area.height / 2);
        tryVerify(() => area.activeFocus, 500);
        compare(findChild(area, "focus-ring").visible, false);
        picker.close();
        restoreTestWindow();
    }

    function test_colorPickerTogglesFromItsAnchor() {
        // The picker needs room below its button, more than cardWindow has.
        const tall = createTemporaryObject(tallWindowComponent, testCase);
        tall.requestActivate();
        wait(100);
        const swatch = createTemporaryObject(colorButtonComponent, tall.contentItem, {
            x: 20,
            y: 20
        });
        const picker = createTemporaryObject(pickerComponent, tall.contentItem);
        swatch.clicked.connect(() => picker.toggleFor(swatch, swatch.color, "Accent"));
        mouseClick(swatch, swatch.width / 2, swatch.height / 2);
        tryCompare(picker, "opened", true);
        mouseClick(swatch, swatch.width / 2, swatch.height / 2);
        tryCompare(picker, "visible", false);
        mouseClick(swatch, swatch.width / 2, swatch.height / 2);
        tryCompare(picker, "opened", true);
        mouseClick(tall.contentItem, 390, 700);
        tryCompare(picker, "visible", false);
        restoreTestWindow();
    }
}
