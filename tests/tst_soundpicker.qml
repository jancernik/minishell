import QtTest
import qs.services

TestCase {
    id: testCase
    name: "SoundPicker"

    function init() {
        SoundPicker.finish();
        OsdService.reset();
        HyprlandService.answeredSoundKeys = [];
        const names = ["Dac", "Headphones", "Television"];
        AudioService.reset(names.map(name => AudioService.device(name, 0.5)), [AudioService.device("Microphone", 1)]);
    }

    function cleanup() {
        SoundPicker.finish();
    }

    function test_eachPressSwitchesAtOnce() {
        verify(SoundPicker.step("output"));
        compare(AudioService.calls, ["choose output Headphones quietly"]);
        verify(SoundPicker.step("output"));
        compare(AudioService.calls[1], "choose output Television quietly");
        compare(OsdService.deviceRequests, ["output Dac Headphones", "output Headphones Television"]);
        SoundPicker.release();
        compare(AudioService.calls.length, 2);
    }

    function test_fastPressesDoNotWaitForTheConfirmation() {
        AudioService.confirms = false;
        for (let i = 0; i < 4; ++i)
            SoundPicker.step("output");
        compare(AudioService.sinkNode.name, "Dac");
        compare(AudioService.pendingOutput.name, "Headphones");
    }

    function test_aShortPressIsShownForAMoment() {
        SoundPicker.step("output");
        SoundPicker.release();
        verify(SoundPicker.active);
        wait(200);
        verify(SoundPicker.active);
        tryCompare(SoundPicker, "active", false, 400);
    }

    function test_lettingGoAfterThatEndsItAtOnce() {
        SoundPicker.step("output");
        wait(450);
        verify(SoundPicker.active);
        SoundPicker.release();
        verify(!SoundPicker.active);
    }

    function test_anotherPressKeepsItUp() {
        SoundPicker.step("output");
        SoundPicker.release();
        wait(200);
        SoundPicker.step("output");
        wait(250);
        verify(SoundPicker.active);
        SoundPicker.release();
        tryCompare(SoundPicker, "active", false, 400);
    }

    function test_itEndsWhenLettingGoWentUnnoticed() {
        SoundPicker.step("output");
        const most = findChild(SoundPicker, "most");
        most.interval = 400;
        tryCompare(SoundPicker, "active", false, 600);
        verify(!SoundPicker.held);
        most.interval = 5000;
    }

    function test_goingToTheMicrophoneKeepsTheOutput() {
        SoundPicker.step("output");
        SoundPicker.step("input");
        SoundPicker.release();
        compare(AudioService.calls, ["choose output Headphones quietly"]);
        compare(AudioService.sinkNode.name, "Headphones");
        compare(OsdService.deviceRequests[1], "input Microphone Microphone");
    }

    function test_aDeviceThatDisappearedIsSteppedOver() {
        SoundPicker.step("output");
        AudioService.outputs = AudioService.outputs.filter(device => device.name !== "Television");
        SoundPicker.step("output");
        compare(AudioService.sinkNode.name, "Dac");
    }

    function test_withoutAReadoutItOnlySwitches_data() {
        return [
            {
                tag: "shown by the Sound panel",
                withheld: ["audio-output"],
                shows: true
            },
            {
                tag: "no monitor",
                withheld: [],
                shows: false
            }
        ];
    }

    function test_withoutAReadoutItOnlySwitches(data) {
        OsdService.withheldKeys = data.withheld;
        OsdService.shows = data.shows;
        verify(SoundPicker.step("output"));
        verify(!SoundPicker.active);
        compare(AudioService.calls, ["choose output Headphones"]);
    }

    function test_nothingToStepToIsRefused() {
        verify(!SoundPicker.step("other"));
        AudioService.reset([], []);
        verify(!SoundPicker.step("output"));
        AudioService.outputs = [AudioService.device("Dac", 1)];
        AudioService.available = false;
        verify(!SoundPicker.step("output"));
        verify(!SoundPicker.active);
    }

    function test_onlyAHandledKeyIsAnswered() {
        HyprlandService.soundKeyPressed("output", 4);
        compare(HyprlandService.answeredSoundKeys, [4]);
        verify(SoundPicker.held);
        HyprlandService.soundKeyReleased();
        verify(!SoundPicker.held);
        AudioService.available = false;
        HyprlandService.soundKeyPressed("output", 5);
        compare(HyprlandService.answeredSoundKeys, [4]);
    }
}
