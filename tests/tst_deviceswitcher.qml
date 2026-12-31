import QtQuick
import QtTest
import qs.services
import qs.theme
import "../ui/liquid" as UI
import "../ui/liquid/DeviceSwitcherLayout.js" as DeviceSwitcherLayout

TestCase {
    id: testCase
    name: "DeviceSwitcher"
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
        UI.OsdDrawer {}
    }

    Component {
        id: sceneComponent
        Item {}
    }

    function init() {
        Theme.liquidMotionDuration = 300;
        SoundPicker.finish();
        const names = ["Dac", "Headphones", "Television"];
        AudioService.reset(names.map(name => AudioService.device(name, 0.5)), [AudioService.device("Microphone", 1)]);
    }

    function cleanup() {
        SoundPicker.finish();
        Theme.liquidMotionDuration = 0;
    }

    // Presses the key, as SoundPicker does with the real readout.
    function press(osd, from, to, kind = "output") {
        SoundPicker.active = true;
        verify(osd.showDevices(kind, from, to));
    }

    function test_theMarkLeavesTheOldDeviceWithTheFirstFrame() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Dac", "Headphones");
        const pane = osd._activePane;
        const mark = findChild(pane, "device-mark");
        const target = pane.placeOf(1).x;
        compare(osd.currentKey, "audio-output");
        compare(mark.x, 0);
        tryVerify(() => mark.x > 0 && mark.x < target, 200);
        verify(!osd.settled || osd._contentLevel < 1);
        tryVerify(() => mark.x === target);
    }

    function test_aChangedLayoutDoesNotMoveTheMark() {
        const narrow = createTemporaryObject(sceneComponent, window);
        const osd = createTemporaryObject(osdComponent, narrow);
        press(osd, "Headphones", "Dac");
        const pane = osd._activePane;
        const mark = findChild(pane, "device-mark");
        compare(pane.layout.columns, 1);
        verify(mark.y > 0);
        narrow.width = 1000;
        narrow.height = 600;
        compare(mark.y, 0);
        verify(mark.x > 0);
    }

    function test_withoutMotionTheMarkIsThereAtOnce() {
        Theme.liquidMotionDuration = 0;
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Dac", "Headphones");
        const pane = osd._activePane;
        tryVerify(() => findChild(pane, "device-mark").x === pane.placeOf(1).x);
    }

    function test_anotherPressRedirectsTheMark() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Dac", "Headphones");
        const mark = findChild(osd._activePane, "device-mark");
        tryVerify(() => mark.x > 20);
        const before = mark.x;
        press(osd, "Headphones", "Dac");
        verify(Math.abs(mark.x - before) < 1);
        tryVerify(() => mark.x === 0);
    }

    function test_itRisesAtTheOldDeviceAndSinksAtTheNewOne() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Dac", "Television");
        const middle = osd.sceneWidth / 2;
        verify(osd.emergeFrom < middle);
        verify(osd.emergeWidth > 100);
        tryCompare(osd, "settled", true);
        SoundPicker.finish();
        verify(osd.emergeFrom > middle);
        verify(!osd.open);
    }

    function test_itFollowsThePickerAndHasNoTimerOfItsOwn() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Dac", "Headphones");
        compare(findChild(osd, "osd-dismiss-timer").running, false);
        wait(400);
        verify(osd.open);
        SoundPicker.finish();
        verify(!osd.open);
        // Pressed again while it closes, it comes back.
        press(osd, "Headphones", "Television");
        verify(osd.open);
        compare(osd._activePane.markedIndex, 2);
    }

    function test_itIsFasterThanTheOtherReadouts() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.showMessage({
            key: "note",
            text: "Copied"
        }));
        compare(osd.duration, 300);
        press(osd, "Dac", "Headphones");
        verify(osd.duration < 200);
        Theme.liquidMotionDuration = 0;
        compare(osd.duration, 0);
    }

    function test_theMicrophoneHasItsOwnReadout() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Dac", "Headphones");
        const outputs = osd._activePane;
        press(osd, "Microphone", "Microphone", "input");
        verify(osd._activePane !== outputs);
        compare(osd.currentKey, "audio-input");
        compare(findChild(osd._activePane, "device-mark").x, 0);
        verify(!osd.showDevices("other", "", ""));
    }

    function test_anotherReadoutTakesOverAndClosesByItself() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Dac", "Headphones");
        verify(osd.showLevel({
            key: "audio-volume",
            label: "Volume",
            value: 40
        }));
        verify(findChild(osd, "osd-dismiss-timer").running);
        SoundPicker.finish();
        verify(osd.open);
        compare(osd.currentKey, "audio-volume");
    }

    function test_aHeldReadoutReturns() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.holdMessage({
            key: "script:dictation",
            text: "Listening"
        }));
        press(osd, "Dac", "Headphones");
        SoundPicker.finish();
        verify(osd.open);
        compare(osd.currentKey, "script:dictation");
    }

    function test_devicesShareRowsOfEqualCells_data() {
        return [[0, 1, 1], [1, 1, 1], [4, 4, 1], [5, 3, 2], [9, 4, 3]].map(([count, columns, rows]) => ({
                    tag: String(count),
                    count,
                    columns,
                    rows
                }));
    }

    function test_devicesShareRowsOfEqualCells(data) {
        const layout = DeviceSwitcherLayout.devices(data.count, 100, 2500, sizes);
        compare(layout.columns, data.columns);
        compare(layout.rows, data.rows);
        compare(layout.height, data.rows * 50 + 22);
    }

    function test_cellsFollowTheNamesAndTheScreen() {
        compare(DeviceSwitcherLayout.devices(3, 120, 2500, sizes).cell, 178);
        compare(DeviceSwitcherLayout.devices(3, 10, 2500, sizes).cell, DeviceSwitcherLayout.narrowestCell);
        compare(DeviceSwitcherLayout.devices(3, 900, 2500, sizes).cell, DeviceSwitcherLayout.widestCell);
        const narrow = DeviceSwitcherLayout.devices(4, 900, 400, sizes);
        compare(narrow.columns, 2);
        compare(narrow.width, 400);
        verify(DeviceSwitcherLayout.devices(2, 100, 100, sizes).width <= 100);
    }
}
