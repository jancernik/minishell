import QtQuick
import QtTest
import qs.services
import qs.theme
import "../liquid" as Liquid
import "../ui/liquid" as UI
import "../ui/liquid/SoundReadoutLayout.js" as SoundReadoutLayout

TestCase {
    id: testCase
    name: "SoundReadout"
    when: windowShown

    readonly property var sizes: ({
            cell: 44,
            gap: 6,
            padding: 14,
            inset: 58
        })

    Window {
        id: window
        width: 1000
        height: 600
        visible: true

        Item {
            id: scene
            anchors.fill: parent
        }
    }

    Component {
        id: osdComponent
        UI.OsdDrawer {
            duration: Theme.liquidMotionDuration
        }
    }

    function init() {
        Theme.liquidMotionDuration = 0;
        SoundPicker.cancel();
        mouseMove(scene, 5, 5);
        const names = ["Dac", "Headphones"];
        const outputs = names.map((name, index) => AudioService.device(name, 0.4 + index / 5));
        AudioService.reset(outputs, [AudioService.device("Microphone", 1, true)]);
    }

    function cleanup() {
        Theme.liquidMotionDuration = 0;
    }

    function open(kind, part) {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.showSound(kind, part));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        return osd;
    }

    // Moves the pointer onto the readout, and then a little further.
    function pointAt(osd) {
        const area = osd.contentRect;
        mouseMove(scene, area.x + area.width / 2, area.y + area.height - 30);
        mouseMove(scene, area.x + area.width / 2 + 12, area.y + area.height - 30);
    }

    function screenTop(osd, name) {
        const item = findChild(osd._activePane, name);
        return item.mapToItem(scene, 0, 0).y;
    }

    function test_aKeyShowsOnePart() {
        const osd = open("output", "level");
        const pane = osd._activePane;
        compare(osd.currentKey, "audio-volume");
        compare(osd.acceptsInput, true);
        compare(osd.contentRect.height, 72);
        verify(findChild(pane, "sound-level").visible);
        verify(!findChild(pane, "sound-devices").visible);
        verify(osd.showSound("output", "devices"));
        verify(osd._activePane === pane);
        compare(osd.currentKey, "audio-output");
        verify(!findChild(pane, "sound-level").visible);
        verify(findChild(pane, "sound-devices").visible);
        verify(osd.showSound("input", "level"));
        verify(osd._activePane !== pane);
        compare(osd.currentKey, "audio-microphone");
        compare(osd._activePane.Accessible.description, "Microphone, 100, muted");
        verify(!osd.showSound("other", "level"));
        verify(!osd.showSound("output", "other"));
    }

    function test_onlySoundTakesThePointer() {
        const osd = open("output", "level");
        verify(osd.showMessage({
            key: "note",
            text: "Copied"
        }));
        compare(osd.acceptsInput, false);
    }

    function test_pointingOpensTheOtherPartAbove_data() {
        return [
            {
                tag: "level",
                still: "sound-level",
                added: "sound-devices"
            },
            {
                tag: "devices",
                still: "sound-devices",
                added: "sound-level"
            }
        ];
    }

    function test_pointingOpensTheOtherPartAbove(data) {
        const osd = open("output", data.tag);
        const before = screenTop(osd, data.still);
        const width = osd.contentRect.width;
        pointAt(osd);
        tryCompare(osd._activePane, "expanded", true);
        tryCompare(osd.contentRect, "height", 124);
        compare(osd.contentRect.width, width);
        compare(screenTop(osd, data.still), before);
        verify(screenTop(osd, data.added) < before);
        // The other key does not swap the two.
        osd.showSound("output", data.tag === "level" ? "devices" : "level");
        compare(screenTop(osd, data.still), before);
    }

    function test_thePartThatWasThereStaysStillWhileThePanelGrows() {
        Theme.liquidMotionDuration = 300;
        const osd = open("output", "level");
        const before = screenTop(osd, "sound-level");
        pointAt(osd);
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Switching);
        let frames = 0;
        while (osd.phase === Liquid.LiquidContainer.Phase.Switching && frames < 200) {
            verify(Math.abs(screenTop(osd, "sound-level") - before) < 0.5);
            wait(8);
            ++frames;
        }
        verify(frames > 3);
    }

    function test_aRestingPointerOpensNothing() {
        const osd = createTemporaryObject(osdComponent, scene);
        mouseMove(scene, 500, 570);
        verify(osd.showSound("output", "level"));
        tryCompare(osd, "phase", Liquid.LiquidContainer.Phase.Open);
        wait(50);
        compare(osd._activePane.expanded, false);
        mouseMove(scene, 520, 570);
        tryCompare(osd._activePane, "expanded", true);
    }

    function test_itStaysWhileItIsUsed() {
        const osd = open("output", "level");
        const timer = findChild(osd, "osd-dismiss-timer");
        pointAt(osd);
        tryCompare(osd, "_engaged", true);
        timer.interval = 20;
        timer.restart();
        tryCompare(timer, "running", false);
        verify(osd.open);
        mouseMove(scene, 5, 5);
        tryCompare(osd, "_engaged", false);
        verify(timer.running);
        timer.interval = 20;
        tryCompare(osd, "open", false);
        tryCompare(osd, "acceptsInput", false);
        // The next one is small again.
        verify(osd.showSound("output", "level"));
        compare(osd._activePane.expanded, false);
    }

    function test_theMarkFollowsTheKeyBeforeSoundDoes() {
        const osd = open("output", "devices");
        const mark = findChild(osd._activePane, "sound-mark");
        const first = mark.x;
        SoundPicker.kind = "output";
        SoundPicker.name = "Headphones";
        verify(mark.x > first);
        verify(osd._engaged);
        AudioService.confirms = false;
        SoundPicker.commit();
        verify(mark.x > first);
        verify(!osd._engaged);
        AudioService.pendingOutput = null;
        compare(mark.x, first);
    }

    function test_theMouseSetsEverything() {
        const osd = open("output", "level");
        pointAt(osd);
        tryCompare(osd.contentRect, "height", 124);
        const pane = osd._activePane;
        const level = findChild(pane, "sound-level");
        mouseClick(level, level.width / 2, 20);
        compare(AudioService.calls, ["set output 0.5"]);
        mouseClick(level, 15, 20);
        compare(AudioService.calls[1], "mute output");
        mouseClick(findChild(pane, "sound-device-1"));
        compare(AudioService.calls[2], "choose output Headphones");
        mouseWheel(level, 60, 20, 0, 60);
        compare(AudioService.calls.length, 3);
        mouseWheel(level, 60, 20, 0, 60);
        compare(AudioService.calls[3], "adjust output 5");
        mouseWheel(level, 60, 20, 0, -120);
        compare(AudioService.calls[4], "adjust output -5");
    }

    function test_theFillShowsTheLevel() {
        const osd = open("output", "level");
        const level = findChild(osd._activePane, "sound-level");
        const fill = findChild(level, "level-fill");
        compare(fill.width, level.width * 0.4);
        AudioService.sinkNode = AudioService.device("Quiet", 0.01);
        compare(fill.width, 20);
        AudioService.sinkNode = AudioService.device("Silent", 0);
        compare(fill.width, 0);
    }

    function test_aHeldReadoutReturnsAfterTheSound() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.holdMessage({
            key: "script:dictation",
            text: "Listening"
        }));
        verify(osd.showSound("output", "level"));
        compare(osd.currentKey, "audio-volume");
        const timer = findChild(osd, "osd-dismiss-timer");
        timer.interval = 20;
        tryCompare(osd, "currentKey", "script:dictation");
        verify(osd.open);
    }

    function test_devicesShareRowsOfEqualCells_data() {
        return [
            {
                tag: "none",
                count: 0,
                columns: 1,
                rows: 1
            },
            {
                tag: "one",
                count: 1,
                columns: 1,
                rows: 1
            },
            {
                tag: "four",
                count: 4,
                columns: 4,
                rows: 1
            },
            {
                tag: "five",
                count: 5,
                columns: 3,
                rows: 2
            },
            {
                tag: "nine",
                count: 9,
                columns: 4,
                rows: 3
            }
        ];
    }

    function test_devicesShareRowsOfEqualCells(data) {
        const layout = SoundReadoutLayout.devices(data.count, 100, 2500, sizes);
        compare(layout.columns, data.columns);
        compare(layout.rows, data.rows);
        verify(layout.width >= SoundReadoutLayout.levelWidth - 0.01);
        verify(layout.height > 0);
    }

    function test_cellsFollowTheNamesAndTheScreen() {
        compare(SoundReadoutLayout.devices(3, 120, 2500, sizes).cell, 178);
        compare(SoundReadoutLayout.devices(3, 900, 2500, sizes).cell, SoundReadoutLayout.widestCell);
        const narrow = SoundReadoutLayout.devices(4, 900, 400, sizes);
        compare(narrow.columns, 2);
        verify(narrow.width <= 400);
        verify(SoundReadoutLayout.devices(2, 100, 100, sizes).width <= 100);
        compare(SoundReadoutLayout.levelPanelWidth(360, 2500), 360);
        compare(SoundReadoutLayout.levelPanelWidth(900, 2500), SoundReadoutLayout.levelWidth);
        compare(SoundReadoutLayout.levelPanelWidth(900, 200), 200);
    }
}
