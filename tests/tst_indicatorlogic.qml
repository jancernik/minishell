import QtQuick
import QtTest
import "../services/IndicatorLogic.js" as IndicatorLogic
import "../ui/components/IconGlyphs.js" as IconGlyphs

TestCase {
    name: "IndicatorLogic"

    function test_networkIconFollowsStateAndStrength() {
        compare(IndicatorLogic.network("wired", -1).icon, "wired");
        compare(IndicatorLogic.network("none", -1).icon, "wifi-disconnected");
        compare(IndicatorLogic.network("none", -1).dimmed, false);
        compare(IndicatorLogic.network("wifi", -1).icon, "wifi-disconnected");
        compare(IndicatorLogic.network("off", 80).icon, "wifi-off");
        verify(IndicatorLogic.network("off", 80).dimmed);
        verify(!IndicatorLogic.network("wired", -1).dimmed);
        verify(!IndicatorLogic.network("wifi", 80).dimmed);
        compare(IndicatorLogic.network("wifi", 0).icon, "wifi-weak");
        compare(IndicatorLogic.network("wifi", 24).icon, "wifi-weak");
        compare(IndicatorLogic.network("wifi", 25).icon, "wifi-fair");
        compare(IndicatorLogic.network("wifi", 50).icon, "wifi-good");
        compare(IndicatorLogic.network("wifi", 75).icon, "wifi");
        compare(IndicatorLogic.network("wifi", 100).icon, "wifi");
    }

    function test_bluetoothIconFollowsState() {
        compare(IndicatorLogic.bluetooth("idle").icon, "bluetooth");
        compare(IndicatorLogic.bluetooth("connected").icon, "bluetooth-connected");
        compare(IndicatorLogic.bluetooth("discovering").icon, "bluetooth-discovering");
        compare(IndicatorLogic.bluetooth("off").icon, "bluetooth-off");
        verify(IndicatorLogic.bluetooth("off").dimmed);
        verify(!IndicatorLogic.bluetooth("idle").dimmed);
        verify(!IndicatorLogic.bluetooth("connected").dimmed);
    }

    function test_drainingRoundsDownAndChargingUp() {
        compare(IndicatorLogic.battery(0, false).icon, "battery-10");
        compare(IndicatorLogic.battery(19, false).icon, "battery-20");
        compare(IndicatorLogic.battery(95, false).icon, "battery-100");
        compare(IndicatorLogic.battery(100, false).icon, "battery-100");
        compare(IndicatorLogic.battery(0, true).icon, "battery-charging-10");
        compare(IndicatorLogic.battery(11, true).icon, "battery-charging-20");
        compare(IndicatorLogic.battery(100, true).icon, "battery-charging-100");
    }

    function test_onlyADrainingBatteryIsLow() {
        verify(IndicatorLogic.battery(20, false).low);
        verify(!IndicatorLogic.battery(21, false).low);
        verify(!IndicatorLogic.battery(10, true).low);
        verify(IndicatorLogic.battery(30, false, 30).low);
        verify(!IndicatorLogic.battery(31, false, 30).low);
    }

    function test_percentFollowsItsSetting() {
        verify(IndicatorLogic.batteryPercentVisible("always", false));
        verify(IndicatorLogic.batteryPercentVisible("low", true));
        verify(!IndicatorLogic.batteryPercentVisible("low", false));
        verify(!IndicatorLogic.batteryPercentVisible("never", true));
    }

    function test_catalogIconsExist() {
        const groups = IndicatorLogic.catalog();
        verify(groups.length > 0);
        for (const group of groups) {
            verify(group.states.length > 0, group.title);
            for (const state of group.states)
                verify(IconGlyphs.glyph(state.icon) !== "", `${group.title} ${state.label}: ${state.icon}`);
        }
    }

    function test_registryNamesHaveGlyphs() {
        for (const name of IconGlyphs.names())
            verify(IconGlyphs.glyph(name) !== "", name);
    }
}
