import QtQuick
import QtTest
import "../ui/drawers/IndicatorDrawerLogic.js" as IndicatorDrawerLogic

TestCase {
    name: "IndicatorDrawerLogic"

    function test_clickToggles() {
        compare(IndicatorDrawerLogic.clickAction(false, "", "sound"), "show");
        compare(IndicatorDrawerLogic.clickAction(true, "sound", "sound"), "hide");
        compare(IndicatorDrawerLogic.clickAction(true, "network", "sound"), "show");
        compare(IndicatorDrawerLogic.clickAction(true, "sound", ""), "none");
    }

    function test_stepPaneFollowsBarOrder() {
        const order = ["bluetooth", "network", "sound", "controls"];
        compare(IndicatorDrawerLogic.stepPane(order, "network", 1), "sound");
        compare(IndicatorDrawerLogic.stepPane(order, "network", -1), "bluetooth");
        compare(IndicatorDrawerLogic.stepPane(order, "bluetooth", -1), "bluetooth");
        compare(IndicatorDrawerLogic.stepPane(order, "controls", 1), "controls");
        compare(IndicatorDrawerLogic.stepPane(order, "battery", 1), "bluetooth");
        compare(IndicatorDrawerLogic.stepPane([], "sound", 1), "");
    }

    function test_wheelStepsOncePerNotch() {
        compare(IndicatorDrawerLogic.wheelStep(0, -120), {
            steps: 1,
            travel: 0
        });
        compare(IndicatorDrawerLogic.wheelStep(0, 120).steps, -1);
        compare(IndicatorDrawerLogic.wheelStep(0, -40), {
            steps: 0,
            travel: -40
        });
        compare(IndicatorDrawerLogic.wheelStep(-100, -40).steps, 1);
        compare(IndicatorDrawerLogic.wheelStep(-100, 60).travel, -40);
    }
}
