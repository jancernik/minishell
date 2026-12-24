import QtQuick
import QtTest
import "../services/ControlsLogic.js" as ControlsLogic

TestCase {
    name: "ControlsLogic"

    function display(connector, value) {
        return {
            connector: connector,
            value: value
        };
    }

    function test_displaysAreNamedLeftToRight() {
        const devices = [display("DP-2", 10), display("DP-1", 20), display("DP-3", 30)];
        const screens = [
            {
                name: "DP-1",
                x: 0,
                y: 0
            },
            {
                name: "DP-2",
                x: 2560,
                y: 0
            },
            {
                name: "DP-3",
                x: 5120,
                y: 0
            }
        ];
        const names = ControlsLogic.displayNames(devices, screens);
        compare(names["DP-1"], "Left");
        compare(names["DP-2"], "Center");
        compare(names["DP-3"], "Right");
    }

    function test_builtInAndUnplacedDisplaysAreNamed() {
        compare(ControlsLogic.displayNames([display("eDP-1", 50)], [])["eDP-1"], "");
        const laptop = ControlsLogic.displayNames([display("eDP-1", 50), display("HDMI-A-1", 50)], []);
        compare(laptop["eDP-1"], "Built-in");
        compare(laptop["HDMI-A-1"], "HDMI-A-1");
        const stacked = ControlsLogic.displayNames([display("DP-1", 1), display("DP-2", 1)], [
            {
                name: "DP-1",
                x: 0,
                y: 1440
            },
            {
                name: "DP-2",
                x: 0,
                y: 0
            }
        ]);
        compare(stacked["DP-2"], "Left");
        compare(stacked["DP-1"], "Right");
        const unplaced = ControlsLogic.displayNames([display("DP-2", 1), display("DP-1", 1)], []);
        compare(unplaced["DP-1"], "Left");
        const four = ControlsLogic.displayNames([display("A", 1), display("B", 1), display("C", 1), display("D", 1)], []);
        compare(four["C"], "C");
    }

    function test_sharedLevelAveragesKnownLevels() {
        compare(ControlsLogic.sharedLevel([10, 31]), 21);
        compare(ControlsLogic.sharedLevel([-1, 40]), 40);
        compare(ControlsLogic.sharedLevel([0, 40]), 20);
        compare(ControlsLogic.sharedLevel([]), -1);
    }

    function test_requestedLevelsShowUntilReported() {
        const levels = ControlsLogic.levelMap([display("DP-1", 20), display("DP-2", null)]);
        compare(levels["DP-1"], 20);
        compare(levels["DP-2"], null);
        compare(ControlsLogic.unreported({
            "DP-1": 20,
            "DP-2": 50
        }, levels), {
            "DP-2": 50
        });
        compare(ControlsLogic.shownLevel(20, 55), 55);
        compare(ControlsLogic.shownLevel(20, undefined), 20);
        compare(ControlsLogic.shownLevel(null, undefined), -1);
        verify(ControlsLogic.sameDisplays([display("DP-1", 1)], [display("DP-1", 2)]));
        verify(!ControlsLogic.sameDisplays([display("DP-1", 1)], [display("DP-2", 1)]));
        verify(!ControlsLogic.sameDisplays([display("DP-1", 1), display("DP-2", 1)], [display("DP-1", 1), display("DP-3", 1)]));
        verify(!ControlsLogic.sameDisplays([display("DP-1", 1)], []));
    }

    function test_everyDisplayHasAnOsdKey() {
        compare(ControlsLogic.osdKeys([display("DP-1", 1)]), ["brightness:all", "keyboard", "brightness:DP-1"]);
    }

    function test_keyboardStepsAreNamed() {
        compare(ControlsLogic.keyboardText(0, 3), "Off");
        compare(ControlsLogic.keyboardText(2, 3), "Medium");
        compare(ControlsLogic.keyboardText(1, 1), "On");
        compare(ControlsLogic.keyboardText(1, 2), "Low");
        compare(ControlsLogic.keyboardText(2, 2), "High");
        compare(ControlsLogic.keyboardText(5, 10), "50%");
        compare(ControlsLogic.keyboardText(-1, 3), "–");
        compare(ControlsLogic.keyboardText(1, 0), "–");
    }

    function test_keyboardChoicesNeedFewSteps() {
        compare(ControlsLogic.keyboardChoices(3).map(choice => choice.label), ["Off", "Low", "Medium", "High"]);
        compare(ControlsLogic.keyboardChoices(3)[2].value, 2);
        compare(ControlsLogic.keyboardChoices(255), []);
        compare(ControlsLogic.keyboardChoices(0), []);
    }

    function test_keyboardStepFitsTheOsd() {
        compare(ControlsLogic.keyboardStep(0, 3), "Off");
        compare(ControlsLogic.keyboardStep(2, 3), "2/3");
        compare(ControlsLogic.keyboardStep(1, 1), "On");
        compare(ControlsLogic.keyboardStep(4, 3), "–");
        compare(ControlsLogic.keyboardStep(128, 255), "50");
    }

    function test_keyboardValueReadsSysfs() {
        compare(ControlsLogic.keyboardValue("3\n"), 3);
        compare(ControlsLogic.keyboardValue(""), -1);
        compare(ControlsLogic.keyboardValue("x"), -1);
    }

    function test_airplaneNeedsEveryRadioBlocked() {
        const radios = soft => JSON.stringify({
                rfkilldevices: soft.map(state => ({
                            type: "wlan",
                            soft: state,
                            hard: "unblocked"
                        }))
            });
        compare(ControlsLogic.airplane(radios(["blocked", "blocked"])), true);
        compare(ControlsLogic.airplane(radios(["blocked", "unblocked"])), false);
        compare(ControlsLogic.airplane(radios([])), null);
        compare(ControlsLogic.airplane("not json"), null);
    }

    function test_logOutUsesALuaDispatcher() {
        compare(ControlsLogic.sessionCommands.lock, ["loginctl", "lock-session"]);
        const logOut = ControlsLogic.sessionCommands.logOut;
        compare(logOut.slice(0, 2), ["sh", "-c"]);
        // Legacy dispatchers such as `hyprctl dispatch exit` fail under the Lua configuration.
        verify(logOut[2].includes("hyprctl dispatch 'hl.dsp.exit()'"), logOut[2]);
        verify(!/dispatch exit\b/.test(logOut[2]), logOut[2]);
    }
}
