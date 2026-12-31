import QtTest
import qs.services

TestCase {
    id: testCase
    name: "SoundPicker"

    function init() {
        SoundPicker.cancel();
        OsdService.reset();
        HyprlandService.answeredSoundKeys = [];
        const names = ["Dac", "Headphones", "Television"];
        AudioService.reset(names.map(name => AudioService.device(name, 0.5)), [AudioService.device("Microphone", 1)]);
    }

    function test_soundMovesOnlyWhenTheKeyIsLetGo() {
        verify(SoundPicker.step("output"));
        compare(SoundPicker.name, "Headphones");
        verify(SoundPicker.step("output"));
        compare(SoundPicker.name, "Television");
        compare(OsdService.deviceRequests, ["output Dac Headphones", "output Dac Television"]);
        compare(AudioService.calls, []);
        SoundPicker.commit();
        compare(AudioService.calls, ["choose output Television quietly"]);
        verify(!SoundPicker.active);
    }

    function test_steppingAroundChangesNothing() {
        for (let i = 0; i < 3; ++i)
            SoundPicker.step("output");
        compare(SoundPicker.name, "Dac");
        SoundPicker.commit();
        compare(AudioService.calls, []);
    }

    function test_theNextStepStartsAtADeviceThatIsStillPending() {
        AudioService.confirms = false;
        SoundPicker.step("output");
        SoundPicker.commit();
        compare(AudioService.sinkNode.name, "Dac");
        SoundPicker.step("output");
        compare(SoundPicker.name, "Television");
        compare(OsdService.deviceRequests[1], "output Headphones Television");
    }

    function test_aDeviceThatDisappearsIsSteppedOver() {
        SoundPicker.step("output");
        AudioService.outputs = AudioService.outputs.filter(device => device.name !== "Headphones");
        SoundPicker.step("output");
        compare(SoundPicker.name, "Television");
    }

    function test_theOnlyDeviceIsShown() {
        verify(SoundPicker.step("input"));
        compare(SoundPicker.name, "Microphone");
        compare(OsdService.deviceRequests, ["input Microphone Microphone"]);
        SoundPicker.commit();
        compare(AudioService.calls, []);
    }

    function test_withoutAReadoutTheChangeIsImmediate_data() {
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

    function test_withoutAReadoutTheChangeIsImmediate(data) {
        OsdService.withheldKeys = data.withheld;
        OsdService.shows = data.shows;
        verify(SoundPicker.step("output"));
        verify(!SoundPicker.active);
        compare(AudioService.calls, ["cycle output"]);
    }

    function test_openingTheSoundPanelWhileSteppingLetsGoOfTheDevice() {
        SoundPicker.step("output");
        OsdService.withheldKeys = ["audio-output"];
        SoundPicker.step("output");
        verify(!SoundPicker.active);
        SoundPicker.commit();
        compare(AudioService.calls, ["cycle output"]);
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
        HyprlandService.soundKeyReleased();
        compare(AudioService.calls, ["choose output Headphones quietly"]);
        AudioService.available = false;
        HyprlandService.soundKeyPressed("output", 5);
        compare(HyprlandService.answeredSoundKeys, [4]);
    }
}
