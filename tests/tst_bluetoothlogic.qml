import QtQuick
import QtTest
import "../services/BluetoothLogic.js" as BluetoothLogic

TestCase {
    name: "BluetoothLogic"

    function device(fields) {
        return Object.assign({
            name: "",
            deviceName: "",
            address: "00:00:00:00:00:00",
            icon: "",
            connected: false,
            paired: false,
            bonded: false,
            state: BluetoothLogic.Disconnected,
            pairing: false,
            batteryAvailable: false,
            battery: 0
        }, fields);
    }

    function test_labelSkipsAddresses() {
        compare(BluetoothLogic.label(device({
            name: "Phones"
        })), "Phones");
        compare(BluetoothLogic.label(device({
            name: "88-C9-E8-78-1C-E7",
            deviceName: "Remote name"
        })), "Remote name");
        compare(BluetoothLogic.label(device({
            name: "88:C9:E8:78:1C:E7"
        })), "");
        compare(BluetoothLogic.label(null), "");
    }

    function test_sectionFollowsLinkAndPairing() {
        const connected = device({
            connected: true,
            paired: true
        });
        const leaving = device({
            paired: true,
            state: BluetoothLogic.Disconnecting
        });
        const known = device({
            bonded: true
        });
        const nearby = device({
            name: "Pixel"
        });
        const anonymous = device({
            name: "11:22:33:44:55:66"
        });
        compare(BluetoothLogic.section(connected, true), "connected");
        compare(BluetoothLogic.section(leaving, true), "connected");
        compare(BluetoothLogic.section(known, true), "known");
        compare(BluetoothLogic.section(nearby, true), "nearby");
        compare(BluetoothLogic.section(anonymous, true), "");
        compare(BluetoothLogic.section(connected, false), "known");
        compare(BluetoothLogic.section(known, false), "known");
        compare(BluetoothLogic.section(nearby, false), "");
    }

    function test_arrangeGroupsAndSorts() {
        const devices = [device({
                name: "Zed",
                address: "1",
                paired: true
            }), device({
                name: "Pixel",
                address: "2"
            }), device({
                name: "Buds",
                address: "3",
                paired: true,
                connected: true
            }), device({
                name: "Alpha",
                address: "4",
                paired: true
            }), device({
                name: "Alpha",
                address: "0",
                paired: true
            })];
        const arranged = BluetoothLogic.arrange(devices, true);
        compare(arranged.map(entry => entry.device.address), ["3", "0", "4", "1", "2"]);
        compare(arranged.map(entry => entry.section), ["connected", "known", "known", "known", "nearby"]);
        compare(BluetoothLogic.count(arranged, "known"), 3);
        compare(BluetoothLogic.arrange(devices, false).map(entry => entry.device.address), ["0", "4", "3", "1"]);
    }

    function test_eachSectionIsTitled() {
        const devices = [device({
                name: "Buds",
                address: "B",
                paired: true,
                connected: true
            }), device({
                name: "Keys",
                address: "K",
                paired: true
            })];
        const entries = BluetoothLogic.listEntries(BluetoothLogic.arrange(devices, true), true);
        compare(entries.map(entry => entry.key), ["title:connected", "B", "title:known", "K", "title:nearby"]);
        compare(entries[1].kind, "device");
        compare(entries[1].section, "connected");

        const off = BluetoothLogic.listEntries(BluetoothLogic.arrange(devices, false), false);
        compare(off.map(entry => entry.key), ["title:known", "B", "K"]);
    }

    function test_deviceIconFollowsItsKind() {
        compare(BluetoothLogic.deviceIcon("audio-headset"), "headphones");
        compare(BluetoothLogic.deviceIcon("audio-headphones"), "headphones");
        compare(BluetoothLogic.deviceIcon("audio-card"), "speaker");
        compare(BluetoothLogic.deviceIcon("input-keyboard"), "keyboard");
        compare(BluetoothLogic.deviceIcon("input-mouse"), "mouse");
        compare(BluetoothLogic.deviceIcon("input-gaming"), "gamepad");
        compare(BluetoothLogic.deviceIcon("phone"), "phone");
        compare(BluetoothLogic.deviceIcon("computer"), "laptop");
        compare(BluetoothLogic.deviceIcon("audio-speakers"), "speaker");
        compare(BluetoothLogic.deviceIcon("video-display"), "display");
        compare(BluetoothLogic.deviceIcon("camera-video"), "display");
        compare(BluetoothLogic.deviceIcon("printer"), "printer");
        compare(BluetoothLogic.deviceIcon(""), "bluetooth");
        compare(BluetoothLogic.deviceIcon(undefined), "bluetooth");
    }

    function test_batteryLevelsRoundUpToAnIcon() {
        compare(BluetoothLogic.batteryPercent(device({})), -1);
        compare(BluetoothLogic.batteryPercent(device({
            batteryAvailable: true,
            battery: 0.904
        })), 90);
        compare(BluetoothLogic.batteryPercent(device({
            batteryAvailable: true,
            battery: 1.2
        })), 100);
        compare(BluetoothLogic.batteryIcon(0), "battery-10");
        compare(BluetoothLogic.batteryIcon(-1), "");
        compare(BluetoothLogic.batteryIcon(3), "battery-10");
        compare(BluetoothLogic.batteryIcon(90), "battery-90");
        compare(BluetoothLogic.batteryIcon(91), "battery-100");
    }

    function test_busyWhileConnectingOrPairing() {
        verify(BluetoothLogic.busy(device({
            state: BluetoothLogic.Connecting
        })));
        verify(BluetoothLogic.busy(device({
            pairing: true
        })));
        verify(!BluetoothLogic.busy(device({
            connected: true,
            state: BluetoothLogic.Connected
        })));
    }
}
