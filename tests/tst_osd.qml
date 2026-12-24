import QtQuick
import QtTest
import qs.services
import qs.theme
import "../liquid" as Liquid
import "../liquid/LiquidSlots.js" as LiquidSlots
import "../ui/liquid" as UI
import "../ui/components" as Components

TestCase {
    id: testCase

    name: "Osd"
    when: windowShown

    Window {
        width: 800
        height: 600
        visible: true

        Item {
            id: scene
            anchors.fill: parent
        }
        Item {
            id: narrowScene
            width: 240
            height: 320
        }
    }

    Component {
        id: osdComponent
        UI.OsdDrawer {
            duration: 0
            deformScale: 0
        }
    }

    Component {
        id: audioIconComponent
        Components.AudioLevelIcon {
            animateGlyph: true
        }
    }

    Component {
        id: brightnessIconComponent
        Components.BrightnessLevelIcon {
            animateIcon: true
        }
    }

    function level(key, value, holdMs) {
        return {
            key,
            label: key === "brightness" ? "Brightness" : "Volume",
            iconName: key,
            value,
            holdMs
        };
    }

    function message(key, text, holdMs, cycleGroup = "", scrollDirection = undefined) {
        return {
            key,
            text,
            iconName: key === "audio-input" ? "mic" : "speaker",
            holdMs,
            cycleGroup,
            scrollDirection
        };
    }

    function cleanup() {
        Theme.osdScrollDirection = "top-to-bottom";
    }

    function centered(osd, width) {
        verify(Math.abs(osd.contentRect.x + osd.contentRect.width / 2 - width / 2) < 0.01);
    }

    function test_osdStartsClosedAndTakesNoInput() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd !== null);
        compare(osd.presentationId, "shell-osd");
        compare(osd.open, false);
        compare(osd.acceptsInput, false);
        compare(LiquidSlots.select([osd], 8, 8).painted.length, 0);
        verify(osd.showLevel(level("volume", 62)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(osd.contentRect.width, 264);
        compare(osd.contentRect.height, 54);
        compare(osd.contentRect.y, 546);
        compare(osd.contentTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        centered(osd, scene.width);
        compare(LiquidSlots.select([osd], 8, 8).painted.length, 1);
        compare(LiquidSlots.select([osd], 8, 8).input.length, 0);
        compare(osd._activePane.request.valueText, "62");
        const rail = findChild(osd._activePane, "osd-level-progress");
        compare(rail.value, 62);
        compare(rail.height, 5);
        compare(rail.implicitHeight, 5);
        verify(rail.width > 100);
    }

    function test_sameLevelCoalescesAndInvalidRequestsPreserveState() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.showLevel(level("volume", 32, 500)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        const pane = osd._activePane;
        verify(osd.showLevel({
            key: "volume",
            label: "Volume",
            value: 1000,
            valueText: "100",
            iconName: "volume",
            holdMs: 999999
        }));
        verify(osd._activePane === pane);
        compare(pane.request.value, 100);
        compare(pane.request.valueText, "100");
        compare(findChild(osd, "osd-dismiss-timer").interval, 10000);
        verify(!osd.showLevel(level("volume", NaN)));
        verify(!osd.showLevel({
            key: "",
            label: "Volume",
            value: 42
        }));
        verify(!osd.showMessage({
            key: "device",
            text: " "
        }));
        verify(osd._activePane === pane);
        compare(pane.request.valueText, "100");
        verify(osd.showLevel({
            key: "volume",
            label: "Volume",
            iconName: "volume",
            value: -2,
            holdMs: -200
        }));
        compare(findChild(osd, "osd-dismiss-timer").interval, 500);
        compare(pane.request.value, 0);
    }

    function test_fixedNumericSlotKeepsProgressStill() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.showLevel(level("brightness", 5)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        const pane = osd._activePane;
        const rail = findChild(pane, "osd-level-progress");
        const text = findChild(pane, "osd-level-value");
        const icon = findChild(pane, "osd-level-brightness-icon");
        compare(icon.percent, 5);
        compare(icon.x, 20);
        const position = rail.x;
        const width = rail.width;
        const valuePosition = text.x;
        compare(text.width, 32);
        compare(text.horizontalAlignment, Text.AlignHCenter);
        compare(text.font.weight, Font.Bold);
        verify(!text.truncated);
        compare(rail.x + width / 2, pane.paneWidth / 2);
        compare(text.text, "5");
        verify(osd.showLevel(level("brightness", 100)));
        verify(osd._activePane === pane);
        compare(osd.contentSwitching, false);
        compare(icon.percent, 100);
        compare(text.text, "100");
        verify(!text.truncated);
        compare(text.width, 32);
        compare(text.x, valuePosition);
        compare(rail.x, position);
        compare(rail.width, width);
        verify(osd.showLevel(level("brightness", 0)));
        compare(icon.percent, 0);
        compare(text.text, "0");
        compare(rail.width, width);

        const narrow = createTemporaryObject(osdComponent, narrowScene);
        verify(narrow.showLevel(level("brightness", 70)));
        tryCompare(narrow, "phase", Liquid.LiquidContainer.Phase.Open);
        const narrowRail = findChild(narrow._activePane, "osd-level-progress");
        compare(narrowRail.x + narrowRail.width / 2, narrow._activePane.width / 2);
    }

    function test_audioIconAndLevelUpdateWithoutPaneFade() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const audio = (volume, muted) => ({
                    key: "audio-volume",
                    label: "Volume",
                    iconName: muted || volume === 0 ? "mute" : "volume",
                    value: muted ? 0 : volume,
                    valueText: String(volume),
                    audioSource: false,
                    storedValue: volume,
                    muted
                });
        verify(osd.showLevel(audio(5, false)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const pane = osd._activePane;
        const rail = findChild(pane, "osd-level-progress");
        const text = findChild(pane, "osd-level-value");
        const icon = findChild(pane, "osd-level-audio-icon");
        compare(icon.iconName, "volume-low");
        compare(icon.x, 20);
        compare(rail.x + rail.width / 2, pane.paneWidth / 2);
        const width = rail.width;
        for (const state of [[5, true, "mute", 0], [5, false, "volume-low", 5], [0, false, "mute", 0], [100, false, "volume", 100]]) {
            verify(osd.showLevel(audio(state[0], state[1])));
            verify(osd._activePane === pane);
            compare(osd.contentSwitching, false);
            compare(pane.opacity, 1);
            compare(icon.iconName, state[2]);
            compare(pane.request.value, state[3]);
            compare(text.text, String(state[0]));
            compare(rail.width, width);
        }
        compare(pane.Accessible.description, "100");
        verify(osd.showLevel(audio(55, true)));
        compare(pane.Accessible.description, "55, muted");
    }

    function test_audioIconCrossfadesBetweenLevels() {
        const icon = createTemporaryObject(audioIconComponent, scene, {
            percent: 5
        });
        verify(icon !== null);
        compare(icon.iconName, "volume-low");
        icon.percent = 55;
        compare(icon.iconName, "volume-medium");
        verify(icon.iconAnimating);
        tryCompare(icon, "iconAnimating", false, 500);
        icon.muted = true;
        compare(icon.iconName, "mute");
        verify(icon.iconAnimating);
        tryCompare(icon, "iconAnimating", false, 500);
    }

    function test_brightnessIconAnimatesWithEachLevelChange() {
        const icon = createTemporaryObject(brightnessIconComponent, scene, {
            percent: 0
        });
        verify(icon !== null);
        const glyph = findChild(icon, "brightness-glyph");
        verify(glyph !== null);
        const color = glyph.color;
        compare(icon.visualScale, 0.72);
        compare(glyph.opacity, 1);
        icon.percent = 100;
        wait(40);
        verify(icon.displayedPercent > 0 && icon.displayedPercent < 100);
        compare(glyph.opacity, 1);
        compare(glyph.color, color);
        tryCompare(icon, "displayedPercent", 100, 500);
        compare(icon.visualScale, 1);
        icon.percent = 30;
        wait(40);
        verify(icon.displayedPercent > 30 && icon.displayedPercent < 100);
        tryCompare(icon, "displayedPercent", 30, 500);
        verify(icon.visualScale > 0.72 && icon.visualScale < 1);
        compare(glyph.opacity, 1);
        compare(glyph.color, color);
    }

    function test_shortDeviceNamesKeepOnlyContentPadding() {
        const osd = createTemporaryObject(osdComponent, scene);
        const group = "audio-output";
        for (const name of ["TV", "DAC", "USB DAC"]) {
            verify(osd.showMessage(message(group, name, undefined, group)));
            tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
            const pane = osd._activePane;
            const viewport = findChild(pane, "osd-message-switcher");
            tryVerify(() => Math.abs(osd.contentRect.width - viewport.textWidth - 64) < 1, 500);
            verify(osd.contentRect.width < 180);
            const text = findChild(viewport._activeSlot, "osd-message-text");
            verify(!text.truncated);
            verify(Math.abs(osd.contentRect.width - 42 - text.implicitWidth - 22) < 1);
            compare(text.font.weight, Font.Bold);
            compare(text.y + text.height / 2, pane.height / 2);
            centered(osd, scene.width);
        }
    }

    function test_messageWidthAndElisionStayCentered() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.showLevel(level("volume", 20)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        verify(osd.showMessage(message("output", "Output: Built-in speakers")));
        compare(osd._activePane.request.text, "Output: Built-in speakers");
        centered(osd, scene.width);
        verify(osd.contentRect.width < 520);
        const shortText = findChild(osd._activePane, "osd-message-text");
        verify(!shortText.truncated, `Short message truncated: pane=${osd.contentRect.width}, implicit=${shortText.implicitWidth}, width=${shortText.width}`);
        const longText = "Output: " + "Very long wireless speaker device name ".repeat(8);
        verify(osd.showMessage(message("output", longText)));
        compare(osd.contentRect.width, 520);
        centered(osd, scene.width);
        const text = findChild(osd._activePane, "osd-message-text");
        compare(text.text, longText.trim());
        verify(text.truncated);
        compare(osd._activePane.Accessible.name, longText.trim());

        const narrow = createTemporaryObject(osdComponent, narrowScene);
        verify(narrow.showMessage(message("input", longText)));
        tryCompare(narrow, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(narrow.contentRect.width, narrowScene.width - 32);
        centered(narrow, narrowScene.width);
        verify(findChild(narrow._activePane, "osd-message-text").truncated);
    }

    function test_iconlessScriptMessageUsesBalancedPadding() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.showMessage({
            key: "script:backup",
            text: "Backup complete",
            iconName: ""
        }));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        const pane = osd._activePane;
        const viewport = findChild(pane, "osd-message-switcher");
        const icon = findChild(pane, "osd-message-icon");
        compare(pane.hasIcon, false);
        compare(icon.visible, false);
        compare(viewport.x, 16);
        compare(viewport.targetWidth, pane.width - 32);
        tryVerify(() => Math.abs(osd.contentRect.width - viewport.textWidth - 32) < 1, 500);
        centered(osd, scene.width);
        verify(osd.showMessage({
            key: "script:backup",
            text: "Backup complete",
            iconName: "check"
        }));
        compare(osd._activePane.hasIcon, true);
        compare(findChild(osd._activePane, "osd-message-icon").visible, true);
        compare(findChild(osd._activePane, "osd-message-switcher").x, 42);
    }

    function test_iconlessScriptLevelExpandsProgressBar() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.showLevel({
            key: "script:upload",
            label: "Upload",
            iconName: "",
            value: 72
        }));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        const pane = osd._activePane;
        compare(pane.hasIcon, false);
        compare(findChild(pane, "osd-level-progress").x, 20);
        compare(findChild(pane, "osd-level-progress").value, 72);
        centered(osd, scene.width);
    }

    function test_scriptTextRendersLiterally() {
        const osd = createTemporaryObject(osdComponent, scene);
        const literal = "<b>Backup complete</b>";
        verify(osd.showMessage(message("script", literal)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        const viewport = findChild(osd._activePane, "osd-message-switcher");
        const label = findChild(viewport._activeSlot, "osd-message-text");
        compare(label.text, literal);
        compare(label.textFormat, Text.PlainText);
        verify(osd.showLevel({
            key: "script:upload",
            label: "Upload",
            iconName: "refresh",
            value: 73,
            valueText: "<b>73%</b>"
        }));
        const value = findChild(osd._activePane, "osd-level-value");
        compare(value.textFormat, Text.PlainText);
        compare(value.text, "<b>73%</b>");
    }

    function test_sameKindAndCrossKindSwitchWithoutStacking() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        verify(osd.showLevel(level("volume", 45)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const first = osd._activePane;
        verify(osd.showLevel(level("brightness", 70)));
        compare(osd.phase, Liquid.LiquidContainer.Phase.Open);
        verify(osd.contentSwitching);
        compare(first.request.key, "volume");
        compare(osd._activePane.request.label, "Brightness");
        compare(osd._switchTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        compare(osd._activePane.x, 0);
        compare(osd._activePane.y, 0);
        compare(first.x, 0);
        compare(first.y, 0);
        wait(32);
        verify(osd._activePane.opacity > 0 && osd._activePane.opacity < 1);
        verify(first.opacity > 0 && first.opacity < 1);
        compare(osd._pages.filter(pane => pane.visible).length, 2);
        compare(LiquidSlots.select([osd], 8, 8).painted.length, 1);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        verify(osd.showMessage(message("output", "Output: Studio speakers")));
        compare(osd.phase, Liquid.LiquidContainer.Phase.Switching);
        verify(osd.contentRect.width !== 264);
        centered(osd, scene.width);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        compare(osd._pages.filter(pane => pane.visible).length, 1);
    }

    function test_cycleGroupScrollsTextOnlyAndDifferentGroupFades() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const output = "audio-output";
        const input = "audio-input";
        verify(osd.showMessage(message(output, "Speakers", undefined, output)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const pane = osd._activePane;
        const icon = findChild(pane, "osd-message-icon");
        const text = findChild(pane, "osd-message-switcher");
        compare(icon.name, "speaker");
        compare(pane.Accessible.name, "Output: Speakers");
        verify(osd.showMessage(message(output, "Headset", undefined, output)));
        verify(osd._activePane === pane);
        compare(osd.contentSwitching, false);
        compare(text.scrolling, true);
        compare(text._outgoingSlot.copy, "Speakers");
        compare(text._activeSlot.copy, "Headset");
        compare(text.height, 56);
        compare(text._activeSlot.y, -text.height);
        compare(icon.y, 18);
        compare(icon.opacity, 1);
        verify(text.clip);
        wait(32);
        verify(text._outgoingSlot.y > 0 && text._activeSlot.y > -text.height && text._activeSlot.y < 0);
        compare(icon.y, 18);
        tryCompare(text, "scrolling", false, 600);
        compare(pane.Accessible.name, "Output: Headset");
        centered(osd, scene.width);
        verify(osd.showMessage(message(output, "Headset", undefined, output)));
        verify(osd._activePane === pane);
        compare(text.scrolling, false);

        verify(osd.showMessage(message(input, "USB microphone", undefined, input)));
        const incoming = osd._activePane;
        compare(osd._switchTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        verify(incoming !== pane);
        compare(findChild(incoming, "osd-message-icon").name, "mic");
        compare(incoming.Accessible.name, "Input: USB microphone");
        wait(32);
        verify(incoming.opacity > 0 && pane.opacity < 1);
        tryCompare(osd, "contentSwitching", false, 600);

        verify(osd.showMessage(message(input, "Webcam microphone", undefined, input)));
        const inputText = findChild(incoming, "osd-message-switcher");
        verify(osd._activePane === incoming);
        verify(inputText.scrolling);
        compare(findChild(incoming, "osd-message-icon").y, 18);
        wait(32);
        verify(osd.showLevel(level("volume", 54)));
        compare(osd._switchTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        compare(osd._activePane.y, 0);
        verify(inputText.clip);
        tryCompare(osd, "contentSwitching", false, 600);
        compare(osd._pages.filter(pane => pane.visible).length, 1);
        compare(findChild(osd, "pane-host").clip, false);
    }

    function test_sameTextDifferentIdentityUsesPaneFade() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        verify(osd.showMessage(message("audio-output", "Shared name", undefined, "audio-output")));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const original = osd._activePane;
        verify(osd.showMessage(message("audio-output", "Shared name", undefined, "other-output")));
        verify(osd._activePane !== original);
        verify(osd.contentSwitching);
        compare(osd._switchTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        tryCompare(osd, "contentSwitching", false, 600);

        const second = osd._activePane;
        verify(osd.showMessage(message("other-key", "Shared name", undefined, "other-output")));
        verify(osd._activePane !== second);
        verify(osd.contentSwitching);
        compare(osd._switchTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
    }

    function test_reverseScrollPreferenceAndPerMessageOverride() {
        Theme.osdScrollDirection = "bottom-to-top";
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const group = "audio-output";
        verify(osd.showMessage(message(group, "Speakers", undefined, group)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const pane = osd._activePane;
        const text = findChild(pane, "osd-message-switcher");
        const icon = findChild(pane, "osd-message-icon");
        verify(osd.showMessage(message(group, "Headset", undefined, group)));
        verify(osd._activePane === pane);
        compare(text._activeSlot.y, text.height);
        wait(32);
        verify(text._outgoingSlot.y < 0 && text._activeSlot.y > 0);
        Theme.osdScrollDirection = "top-to-bottom";
        wait(32);
        verify(text._outgoingSlot.y < 0 && text._activeSlot.y > 0);
        compare(icon.y, 18);
        tryCompare(text, "scrolling", false, 600);

        verify(osd.showMessage(message(group, "USB DAC", undefined, group)));
        compare(text._activeSlot.y, -text.height);
        wait(32);
        verify(text._outgoingSlot.y > 0 && text._activeSlot.y < 0);
        tryCompare(text, "scrolling", false, 600);
        centered(osd, scene.width);

        Theme.osdScrollDirection = "bottom-to-top";
        verify(osd.showMessage(message(group, "Bluetooth", undefined, group, "top-to-bottom")));
        compare(text._activeSlot.y, -text.height);
        compare(icon.y, 18);
        tryCompare(text, "scrolling", false, 600);

        verify(osd.showMessage(message("audio-input", "Microphone", undefined, "audio-input", "bottom-to-top")));
        compare(osd._switchTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        compare(osd._activePane.y, 0);
        tryCompare(osd, "contentSwitching", false, 600);
    }

    function test_invalidScrollDirectionLeavesActiveMessage() {
        const osd = createTemporaryObject(osdComponent, scene);
        const group = "audio-output";
        verify(osd.showMessage(message(group, "Output: Speakers", undefined, group)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        const active = osd._activePane;
        verify(!osd.showMessage(message(group, "Output: Headset", undefined, group, "sideways")));
        verify(!osd.showMessage(message(group, "Output: Headset", undefined, group, null)));
        verify(osd._activePane === active);
        compare(active.request.text, "Output: Speakers");
        compare(active.Accessible.name, "Output: Speakers");
    }

    function test_textScrollDuringCrossKindFadeKeepsIcon() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const group = "audio-output";
        osd.showLevel(level("volume", 52));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        osd.showMessage(message(group, "Speakers", undefined, group));
        wait(35);
        const pane = osd._activePane;
        const opacity = pane.opacity;
        verify(opacity > 0 && opacity < 1);
        osd.showMessage(message(group, "Headset", undefined, group));
        verify(osd._activePane === pane);
        const text = findChild(pane, "osd-message-switcher");
        verify(text.scrolling && text.clip);
        compare(findChild(pane, "osd-message-icon").y, 18);
        verify(Math.abs(pane.opacity - opacity) < 0.08);
        tryCompare(osd, "contentSwitching", false, 600);
        tryCompare(text, "scrolling", false, 600);
        compare(pane.opacity, 1);
    }

    function test_scrollLongToShortKeepsOutgoingWidth() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const group = "audio-output";
        const longText = "Very long wireless speaker name ".repeat(6);
        osd.showMessage(message(group, longText, undefined, group));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const pane = osd._activePane;
        const text = findChild(pane, "osd-message-switcher");
        compare(pane.width, 520);
        const oldWidth = text.targetWidth;
        osd.showMessage(message(group, "USB headset", undefined, group));
        verify(osd._activePane === pane);
        verify(text.scrolling && text.clip);
        compare(text._outgoingSlot.copy, longText.trim());
        compare(text._outgoingSlot.contentWidth, oldWidth);
        tryVerify(() => osd.contentRect.width < 520, 600);
        verify(text.width >= oldWidth);
        centered(osd, scene.width);
        tryCompare(text, "scrolling", false, 600);
        compare(text.width, text.targetWidth);
        compare(findChild(pane, "osd-message-icon").y, 18);
    }

    function test_ungroupedAndReopeningMessagesFade() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const Transition = Liquid.LiquidDrawerGroup.ContentTransition;
        osd.showMessage(message("output", "Output: First", undefined, "audio-output"));
        verify(osd.showMessage(message("output", "Output: Second", undefined, "audio-output")));
        compare(osd._switchTransition, Transition.Fade);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        tryCompare(osd, "contentSwitching", false, 600);
        verify(osd.showMessage(message("output", "Output: Third")));
        compare(osd._switchTransition, Transition.Fade);
        tryCompare(osd, "contentSwitching", false, 600);
        osd.hide();
        verify(osd.showMessage(message("output", "Output: Fourth", undefined, "audio-output")));
        compare(osd._switchTransition, Transition.Fade);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
    }

    function test_rapidGroupedMessagesKeepLatestTextAndOneIcon() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const group = "audio-output";
        verify(osd.showMessage(message(group, "Speakers", undefined, group)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const pane = osd._activePane;
        const text = findChild(pane, "osd-message-switcher");
        const icon = findChild(pane, "osd-message-icon");
        verify(osd.showMessage(message(group, "Headset", undefined, group)));
        const initialOutgoing = text._outgoingSlot;
        compare(initialOutgoing.copy, "Speakers");
        wait(25);
        verify(osd.showMessage(message(group, "USB DAC", undefined, group)));
        verify(osd._activePane === pane);
        compare(text._outgoingSlot.copy, "Headset");
        compare(initialOutgoing.visible, false);
        compare(text._activeSlot.copy, "USB DAC");
        compare(icon.y, 18);
        compare(icon.name, "speaker");
        verify(text.clip && text.scrolling);
        verify(osd.showMessage(message(group, "Bluetooth", undefined, group)));
        compare(text._activeSlot.copy, "Bluetooth");
        compare(pane.Accessible.name, "Output: Bluetooth");
        tryCompare(text, "scrolling", false, 600);
        compare(text._slots.filter(slot => slot.visible).length, 1);
        compare(osd._pages.filter(item => item.visible).length, 1);
    }

    function test_interruptedTextScrollSettlesOnHideAndMotionChange() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        const group = "audio-output";
        verify(osd.showMessage(message(group, "Speakers", undefined, group)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        verify(osd.showMessage(message(group, "Headset", undefined, group)));
        const text = findChild(osd._activePane, "osd-message-switcher");
        verify(text.scrolling);
        Config.applyingValues = true;
        try {
            compare(text.scrolling, false);
            compare(text._activeSlot.copy, "Headset");
            compare(text._slots.filter(slot => slot.visible).length, 1);
        } finally {
            Config.applyingValues = false;
        }
        verify(osd.showMessage(message(group, "USB DAC", undefined, group)));
        verify(text.scrolling);
        osd.hide();
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Closed, 600);
        compare(text.scrolling, false);
        compare(text._outgoingSlot, null);
        compare(text._activeSlot.y, 0);
        verify(osd.showMessage(message(group, "Bluetooth", undefined, group)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const latest = findChild(osd._activePane, "osd-message-switcher");
        compare(latest._activeSlot.copy, "Bluetooth");
        compare(latest.scrolling, false);
    }

    function test_groupedIconChangeFadesAndMotionOffSnaps() {
        const group = "audio-output";
        const still = createTemporaryObject(osdComponent, scene);
        verify(still.showMessage(message(group, "Speakers", undefined, group)));
        tryCompare(still, "phase", Liquid.LiquidContainer.Phase.Open);
        const pane = still._activePane;
        verify(still.showMessage(message(group, "Headset", undefined, group)));
        verify(still._activePane === pane);
        const text = findChild(pane, "osd-message-switcher");
        compare(text.scrolling, false);
        compare(text._activeSlot.copy, "Headset");

        const moving = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        verify(moving.showMessage(message(group, "Speakers", undefined, group)));
        tryCompare(moving, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const previous = moving._activePane;
        const changed = message(group, "Microphone", undefined, group);
        changed.iconName = "mic";
        verify(moving.showMessage(changed));
        verify(moving._activePane !== previous);
        compare(moving._switchTransition, Liquid.LiquidDrawerGroup.ContentTransition.Fade);
        compare(findChild(moving._activePane, "osd-message-icon").name, "mic");
        compare(previous.request.text, "Speakers");
        tryCompare(moving, "contentSwitching", false, 600);
    }

    function test_rapidSwitchKeepsOutgoingSnapshot() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        osd.showMessage(message("output", "Output: First"));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        const first = osd._activePane;
        osd.showMessage(message("output", "Output: Second"));
        wait(25);
        const second = osd._activePane;
        verify(osd.contentSwitching);
        osd.showMessage(message("output", "Output: Third"));
        compare(first.request.text, "Output: First");
        compare(second.request.text, "Output: Second");
        compare(osd._activePane.request.text, "Output: Third");
        verify(osd._activePane !== first && osd._activePane !== second);
        compare(osd._pages.filter(pane => pane.visible).length, 2);
        const latest = osd._activePane;
        osd.showMessage(message("output", "Output: Third"));
        verify(osd._activePane === latest);
        tryCompare(osd, "contentSwitching", false, 600);
        compare(osd._pages.filter(pane => pane.visible).length, 1);
    }

    function test_mixedBurstAlwaysShowsLatest() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 180
        });
        osd.showLevel(level("volume", 48));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        osd.showMessage(message("output", "Output: Studio speakers"));
        wait(25);
        const outgoing = osd._activePane;
        osd.showLevel(level("brightness", 81));
        compare(outgoing.request.text, "Output: Studio speakers");
        osd.showMessage(message("input", "Input: USB microphone"));
        compare(osd._activePane.request.text, "Input: USB microphone");
        centered(osd, scene.width);
        compare(osd._pages.filter(pane => pane.visible).length, 2);
        compare(LiquidSlots.select([osd], 8, 8).painted.length, 1);
        compare(LiquidSlots.select([osd], 8, 8).input.length, 0);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        compare(osd._pages.filter(pane => pane.visible).length, 1);
    }

    function test_defaultsAndConfigApplySettleImmediately() {
        Config.applyingValues = true;
        try {
            const osd = createTemporaryObject(osdComponent, scene, {
                duration: 180
            });
            verify(osd.showLevel({
                key: "volume",
                label: "Volume",
                value: 28,
                iconName: "unknown-icon",
                holdMs: Infinity
            }));
            tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
            compare(osd._activePane.request.iconName, "device");
            compare(findChild(osd, "osd-dismiss-timer").interval, 1800);
            verify(osd.showMessage(message("output", "Output: Desk speakers")));
            compare(findChild(osd, "osd-dismiss-timer").interval, 3000);
            compare(osd.contentSwitching, false);
            compare(osd.phase, Liquid.LiquidContainer.Phase.Open);
        } finally {
            Config.applyingValues = false;
        }
    }

    function test_heldMessageReturnsAfterTransientAndUnlockPausesTimer() {
        const osd = createTemporaryObject(osdComponent, scene);
        const held = message("script:backup", "Backing up", 500);
        verify(osd.holdMessage(held));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        compare(osd._heldLocked, true);
        compare(findChild(osd, "osd-dismiss-timer").running, false);
        wait(570);
        verify(osd.open);
        verify(osd.showLevel(level("volume", 42, 500)));
        compare(osd._activePane.request.key, "volume");
        tryVerify(() => osd._activePane.request.key === "script:backup", 900);
        compare(osd._activePane.request.text, "Backing up");
        verify(!osd.unlockHeld("script:someone-else"));
        verify(osd.unlockHeld("script:backup"));
        verify(!osd.unlockHeld("script:backup"));
        const heldTimer = findChild(osd, "osd-held-timer");
        verify(heldTimer.running);
        wait(160);
        verify(osd.showMessage(message("audio-output", "Speakers", 500, "audio-output")));
        compare(heldTimer.running, false);
        tryVerify(() => osd._activePane.request.key === "script:backup", 900);
        verify(heldTimer.running);
        verify(heldTimer.interval < 500);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Closed, 850);
        compare(osd._held, null);
    }

    function test_unlockDuringTransientStartsTimerAfterReturn() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.holdLevel({
            key: "script:upload",
            label: "Upload",
            iconName: "refresh",
            value: 40,
            holdMs: 500
        }));
        verify(osd.showMessage(message("audio-output", "Headphones", 500, "audio-output")));
        verify(osd.unlockHeld("script:upload"));
        const heldTimer = findChild(osd, "osd-held-timer");
        compare(heldTimer.running, false);
        tryVerify(() => osd._activePane.request.key === "script:upload", 900);
        compare(osd._activePane.request.value, 40);
        compare(heldTimer.interval, 500);
        verify(heldTimer.running);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Closed, 850);
    }

    function test_dismissHeldDoesNotDismissTransient() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.holdMessage(message("script:backup", "Working", 500)));
        verify(osd.holdMessage(message("script:sync", "Syncing", 500)));
        verify(!osd.dismissHeld("script:backup"));
        verify(osd.showLevel(level("volume", 20, 500)));
        verify(osd.dismissHeld("script:sync"));
        verify(!osd.dismissHeld("script:sync"));
        compare(osd._activePane.request.key, "volume");
        wait(100);
        verify(osd.open);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Closed, 850);
        verify(osd.holdMessage(message("script:sync", "Syncing", 500)));
        osd.hide();
        compare(osd._held, null);
        compare(findChild(osd, "osd-held-timer").running, false);
    }

    function test_withdrawingATransientReturnsToTheHeldReadout() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.holdMessage(message("script:dictation", "Recording", 500)));
        verify(osd.showLevel(level("volume", 20, 5000)));
        compare(osd.currentKey, "volume");
        osd.withdraw();
        verify(osd.open);
        compare(osd.currentKey, "script:dictation");
        compare(findChild(osd, "osd-dismiss-timer").running, false);
        osd.withdraw();
        compare(osd.open, false);
        verify(osd.showLevel(level("volume", 20, 5000)));
        osd.withdraw();
        compare(osd.open, false);
    }

    function test_eachRequestRestartsTheTimeout() {
        const osd = createTemporaryObject(osdComponent, scene, {
            duration: 120
        });
        verify(osd.showLevel(level("volume", 40, 500)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        wait(340);
        verify(osd.showLevel(level("volume", 60, 500)));
        wait(230);
        verify(osd.open);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Closed, 950);
        verify(osd.showLevel(level("volume", 10, 500)));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        osd.hide();
        wait(25);
        verify(osd.showMessage(message("output", "Output: Headset", 500)));
        verify(osd.open);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open, 600);
        wait(300);
        const pane = osd._activePane;
        verify(osd.showMessage(message("output", "Output: Headset", 500)));
        verify(osd._activePane === pane);
        wait(260);
        verify(osd.open);
        osd.hide();
        compare(findChild(osd, "osd-dismiss-timer").running, false);
    }
}
