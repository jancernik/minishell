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
        UI.OsdDrawer {
            duration: Theme.liquidMotionDuration
        }
    }

    function init() {
        Theme.liquidMotionDuration = 300;
        SoundPicker.cancel();
        const names = ["Dac", "Headphones", "Television"];
        AudioService.reset(names.map(name => AudioService.device(name, 0.5)), [AudioService.device("Microphone", 1)]);
    }

    function cleanup() {
        SoundPicker.cancel();
        Theme.liquidMotionDuration = 0;
    }

    // Presses the key, as SoundPicker does with the real readout.
    function press(osd, picked, from = "Dac", kind = "output") {
        SoundPicker.kind = kind;
        SoundPicker.name = picked;
        verify(osd.showDevices(kind, from, picked));
    }

    function test_theMarkStartsOnTheDeviceInUseAndMovesOnceItIsSeen() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Headphones");
        const pane = osd._activePane;
        const mark = findChild(pane, "device-mark");
        const start = mark.x;
        verify(!pane.readable);
        compare(pane.markedIndex, 0);
        compare(osd.currentKey, "audio-output");
        tryCompare(pane, "readable", true);
        compare(mark.x, start);
        tryCompare(pane, "markedIndex", 1);
        verify(mark.x < mark.place.x);
        tryVerify(() => mark.x === mark.place.x);
        compare(findChild(pane, "device-ring").x, start);
        // Another press moves on from there.
        press(osd, "Television");
        verify(mark.x < mark.place.x);
        compare(pane.shown, false);
        tryCompare(pane, "shown", true);
        compare(findChild(pane, "device-ring").x, start);
    }

    function test_itStaysWhileTheKeyIsHeldAndClosesWhenItIsLetGo() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Headphones");
        tryCompare(osd._activePane, "shown", true);
        compare(findChild(osd, "osd-dismiss-timer").running, false);
        verify(osd.open);
        SoundPicker.commit();
        compare(osd.open, false);
        compare(AudioService.calls, ["choose output Headphones quietly"]);
    }

    function test_aShortPressStillShowsTheMove() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Headphones");
        SoundPicker.commit();
        compare(AudioService.calls.length, 1);
        verify(osd.open);
        const pane = osd._activePane;
        tryCompare(pane, "shown", true);
        compare(pane.markedIndex, 1);
        compare(osd.open, false);
    }

    function test_aPressWhileItClosesContinuesFromTheNewDevice() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Headphones");
        tryCompare(osd._activePane, "shown", true);
        SoundPicker.commit();
        verify(!osd.open);
        press(osd, "Television", "Headphones");
        const pane = osd._activePane;
        verify(osd.open);
        compare(findChild(pane, "device-ring").place.x, findChild(pane, "device-1").x);
        tryCompare(pane, "shown", true);
        compare(pane.markedIndex, 2);
        verify(osd.open);
    }

    function test_aSingleDeviceShowsAndCloses() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Microphone", "Microphone", "input");
        SoundPicker.commit();
        verify(osd.open);
        tryCompare(osd, "open", false);
        verify(!osd.showDevices("other", "", ""));
    }

    function test_withoutMotionItIsStillSeen() {
        Theme.liquidMotionDuration = 0;
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Headphones");
        SoundPicker.commit();
        verify(osd.open);
        tryCompare(osd._activePane, "markedIndex", 1);
        verify(osd.open);
        tryCompare(osd, "open", false);
    }

    function test_anotherReadoutTakesOverAndClosesByItself() {
        const osd = createTemporaryObject(osdComponent, scene);
        press(osd, "Headphones");
        tryCompare(osd._activePane, "shown", true);
        verify(osd.showLevel({
            key: "audio-volume",
            label: "Volume",
            value: 40
        }));
        verify(findChild(osd, "osd-dismiss-timer").running);
        SoundPicker.commit();
        verify(osd.open);
        compare(osd.currentKey, "audio-volume");
    }

    function test_aHeldReadoutReturns() {
        const osd = createTemporaryObject(osdComponent, scene);
        verify(osd.holdMessage({
            key: "script:dictation",
            text: "Listening"
        }));
        press(osd, "Headphones");
        tryCompare(osd._activePane, "shown", true);
        SoundPicker.commit();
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
