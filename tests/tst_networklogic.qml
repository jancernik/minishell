import QtQuick
import QtTest
import "../services/NetworkLogic.js" as NetworkLogic

TestCase {
    name: "NetworkLogic"

    function network(name, strength, fields) {
        return Object.assign({
            name: name,
            signalStrength: strength,
            security: 3,
            known: false,
            connected: false,
            state: 4
        }, fields ?? {});
    }

    function test_onlyUnknownSecuredNetworksNeedAPassword() {
        verify(NetworkLogic.secured(network("a", 1)));
        verify(!NetworkLogic.secured(network("a", 1, {
            security: NetworkLogic.Open
        })));
        verify(NetworkLogic.needsPassword(network("a", 1)));
        verify(!NetworkLogic.needsPassword(network("a", 1, {
            known: true
        })));
        verify(!NetworkLogic.needsPassword(network("a", 1, {
            security: NetworkLogic.Owe
        })));
    }

    function test_signalIconFollowsStrength() {
        compare(NetworkLogic.signalIcon(network("a", 1)), "wifi");
        compare(NetworkLogic.signalIcon(network("a", 0.6)), "wifi-good");
        compare(NetworkLogic.signalIcon(network("a", 0.3)), "wifi-fair");
        compare(NetworkLogic.signalIcon(network("a", 0.1)), "wifi-weak");
    }

    function test_rankKeepsEarlierOrder() {
        const first = NetworkLogic.rank([network("weak", 0.2), network("strong", 0.9)], {});
        verify(first.strong < first.weak);
        const later = NetworkLogic.rank([network("weak", 0.95), network("strong", 0.1), network("new", 1)], first);
        compare(later.strong, first.strong);
        compare(later.weak, first.weak);
        verify(later.new > later.weak);
        const tied = NetworkLogic.rank([network("b", 0.5), network("a", 0.5)], {});
        verify(tied.a < tied.b);
        compare(NetworkLogic.rank([network("constructor", 0.5)], {}).constructor, 0);
    }

    function test_networksGroupBySectionInRankOrder() {
        const joined = network("home", 0.5, {
            connected: true,
            state: NetworkLogic.Connected
        });
        const saved = network("work", 0.1, {
            known: true
        });
        const networks = [network("b", 0.4), saved, joined, network("a", 0.9), network("", 1)];
        const arranged = NetworkLogic.arrange(networks, NetworkLogic.rank(networks, {}));
        compare(arranged.map(entry => entry.network.name), ["home", "work", "a", "b"]);
        compare(arranged.map(entry => entry.section), ["connected", "saved", "other", "other"]);
    }

    function test_listShowsOnlyWhatIsAvailable() {
        const arranged = NetworkLogic.arrange([network("a", 0.5), network("s", 0.3, {
                known: true
            })], {});
        const state = {
            wifi: true,
            wifiOn: true,
            arranged: arranged,
            othersOpen: false,
            wired: true,
            wiredLink: true,
            wiredConnected: false,
            tailscale: true
        };
        const closed = NetworkLogic.listEntries(state);
        compare(closed.map(entry => entry.key), ["title:saved", "wifi:s", "title:connections", "wired", "tailscale", "title:other"]);
        compare(NetworkLogic.connectionsTitle(closed), "Wired and VPN");

        const open = NetworkLogic.listEntries(Object.assign({}, state, {
            othersOpen: true
        }));
        compare(open.slice(-3).map(entry => entry.key), ["title:other", "wifi:a", "hidden"]);

        const unplugged = NetworkLogic.listEntries(Object.assign({}, state, {
            wiredLink: false
        }));
        compare(unplugged.filter(entry => entry.section === "connections").map(entry => entry.key), ["title:connections", "tailscale"]);
        compare(NetworkLogic.connectionsTitle(unplugged), "VPN");

        const off = NetworkLogic.listEntries(Object.assign({}, state, {
            wifiOn: false,
            wiredConnected: true,
            tailscale: false
        }));
        compare(off.map(entry => entry.key), ["title:connections", "wired"]);
        compare(NetworkLogic.connectionsTitle(off), "Wired");

        const wiredOnly = NetworkLogic.listEntries({
            wifi: false,
            wifiOn: false,
            arranged: [],
            wired: true,
            wiredLink: true,
            wiredConnected: true,
            tailscale: true
        });
        compare(wiredOnly.map(entry => entry.key), ["title:connected", "wired", "title:connections", "tailscale"]);

        const profiles = [
            {
                uuid: "u1",
                name: "s"
            }
        ];
        const withProfiles = NetworkLogic.listEntries(Object.assign({}, state, {
            profiles: profiles
        }));
        compare(withProfiles.slice(-2).map(entry => entry.key), ["title:other", "title:profiles"]);
        const profilesOpen = NetworkLogic.listEntries(Object.assign({}, state, {
            othersOpen: true,
            profiles: profiles,
            profilesOpen: true
        }));
        compare(profilesOpen.slice(-3).map(entry => entry.key), ["hidden", "title:profiles", "profile:u1"]);
    }

    function test_profilesParseAndPutNearbyOnesFirst() {
        const uuid = n => n.repeat(8) + "-" + n.repeat(4) + "-" + n.repeat(4) + "-" + n.repeat(4) + "-" + n.repeat(12);
        const text = [uuid("b"), "Office", "Office 5G", "", uuid("a"), "Cafe", "", uuid("c"), "a\\:b", "a\\:b", "", "junk"].join("\n");
        const profiles = NetworkLogic.wifiProfiles(text);
        compare(profiles.map(profile => profile.name), ["a:b", "Cafe", "Office 5G"]);
        compare(profiles[1].uuid, uuid("a"));
        compare(NetworkLogic.wifiProfiles(""), []);

        const ordered = NetworkLogic.profileOrder(profiles, [network("Office 5G", 0.5)]);
        compare(ordered.map(profile => profile.name), ["Office 5G", "a:b", "Cafe"]);
    }

    function test_wiredDetailShowsTheLinkSpeed() {
        compare(NetworkLogic.speedText(1000), "1 Gb/s");
        compare(NetworkLogic.speedText(2500), "2.5 Gb/s");
        compare(NetworkLogic.speedText(100), "100 Mb/s");
        compare(NetworkLogic.speedText(0), "");
        compare(NetworkLogic.wiredDetail(false, 1000), "Not connected");
        compare(NetworkLogic.wiredDetail(true, 1000), "1 Gb/s");
        compare(NetworkLogic.wiredDetail(true, 0), "Connected");
    }

    function test_addressesAndTailscaleStateParse() {
        compare(NetworkLogic.firstAddress("192.168.50.90/24\n"), "192.168.50.90");
        compare(NetworkLogic.firstAddress("10.0.0.2/8 | 10.0.0.3/8"), "10.0.0.2");
        compare(NetworkLogic.firstAddress(""), "");
        const running = NetworkLogic.tailscaleState('{"BackendState":"Running","Self":{"TailscaleIPs":["fd7a::1","100.1.2.3"]}}');
        compare(running.running, true);
        compare(running.address, "100.1.2.3");
        compare(NetworkLogic.tailscaleState('{"Self":{"TailscaleIPs":["fd7a::1"]}}').address, "fd7a::1");
        compare(NetworkLogic.tailscaleState(""), null);
        compare(NetworkLogic.tailscaleState('{"BackendState":"Stopped"}').running, false);
    }

    function test_busyWhileJoiningOrLeaving() {
        verify(NetworkLogic.busy(network("a", 1, {
            state: NetworkLogic.Connecting
        })));
        verify(NetworkLogic.busy(network("a", 1, {
            state: NetworkLogic.Disconnecting
        })));
        verify(!NetworkLogic.busy(network("a", 1, {
            state: NetworkLogic.Connected
        })));
        verify(!NetworkLogic.busy(null));
    }

    function test_aFirstJoinKeepsItsRowAndPassword() {
        const network = {
            name: "Cafe",
            known: true,
            connected: false,
            state: NetworkLogic.Connecting,
            security: 2
        };
        compare(NetworkLogic.section(network, []), "saved");
        compare(NetworkLogic.section(network, ["Cafe"]), "other");
        verify(!NetworkLogic.needsPassword(network, []));
        verify(NetworkLogic.needsPassword(network, ["Cafe"]));
        compare(NetworkLogic.arrange([network], {}, ["Cafe"])[0].section, "other");
        network.state = NetworkLogic.Disconnecting;
        compare(NetworkLogic.section(network, ["Cafe"]), "other");
        network.connected = true;
        compare(NetworkLogic.section(network, ["Cafe"]), "connected");
    }

    function test_onlyAWrongPasswordLasts() {
        compare(NetworkLogic.lastingFailures({
            a: "password",
            b: "connect"
        }), {
            a: "password"
        });
        compare(NetworkLogic.lastingFailures(undefined), {});
    }

    function test_wrongPasswordsAreToldApart() {
        compare(NetworkLogic.failureKind(NetworkLogic.NoSecrets, false), "password");
        compare(NetworkLogic.failureKind(5, true), "password");
        compare(NetworkLogic.failureKind(5, false), "connect");
    }
}
