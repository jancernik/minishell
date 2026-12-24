import QtQuick
import QtTest
import "../services/OsdRequests.js" as OsdRequests

TestCase {
    name: "OsdRequests"

    function test_messagesGetDefaultsAndAScriptKey(): void {
        const result = OsdRequests.request({
            text: "  Backup\n complete  "
        });
        verify(result !== null);
        compare(result.kind, "message");
        compare(result.monitorName, "");
        compare(result.payload.key, "script:default");
        compare(result.payload.text, "Backup complete");
        compare(result.payload.iconName, "");
        compare(result.payload.cycleGroup, "");
        compare(result.payload.holdMs, undefined);
        compare(result.held, false);
    }

    function test_messageOptionsApplyAndLongTextIsCut(): void {
        const result = OsdRequests.request({
            text: "a".repeat(520),
            key: "audio-output",
            group: "audio-output",
            icon: "check",
            monitor: " DP-2 ",
            scrollDirection: "bottom-to-top",
            holdMs: 4000,
            hold: true
        });
        verify(result !== null);
        compare(result.monitorName, "DP-2");
        compare(result.payload.key, "script:audio-output");
        compare(result.payload.cycleGroup, "script:audio-output");
        compare(result.payload.iconName, "check");
        compare(result.payload.scrollDirection, "bottom-to-top");
        compare(result.payload.text.length, 512);
        verify(result.payload.text.endsWith("…"));
        compare(result.payload.holdMs, 4000);
        compare(result.held, true);
        compare(OsdRequests.request({
            text: "Ready",
            icon: ""
        }).payload.iconName, "");
        compare(OsdRequests.scriptKey("backup"), "script:backup");
        compare(OsdRequests.scriptKey(" "), null);
    }

    function test_levelsNormalizeTheirText(): void {
        const iconless = OsdRequests.request({
            kind: "level",
            label: "Upload",
            value: 25
        });
        compare(iconless.payload.iconName, "");
        const result = OsdRequests.request({
            kind: "level",
            key: "upload",
            label: " Transfer\nprogress ",
            value: 72.5,
            valueText: "73%",
            icon: "refresh",
            holdMs: 2000
        });
        verify(result !== null);
        compare(result.kind, "level");
        compare(result.payload.key, "script:upload");
        compare(result.payload.label, "Transfer progress");
        compare(result.payload.value, 72.5);
        compare(result.payload.valueText, "73%");
        compare(result.payload.iconName, "refresh");
        compare(result.payload.holdMs, 2000);
    }

    function test_limitsAreInclusive(): void {
        const ready = options => OsdRequests.request(Object.assign({
                text: "Ready"
            }, options));
        for (const holdMs of [500, 10000])
            compare(ready({
                holdMs
            }).payload.holdMs, holdMs);
        compare(ready({
            key: "k".repeat(64)
        }).payload.key, "script:" + "k".repeat(64));
        compare(ready({
            key: "k".repeat(65)
        }), null);
        verify(ready({
            icon: "i".repeat(64)
        }) !== null);
        compare(ready({
            icon: "i".repeat(65)
        }), null);
        compare(ready({
            text: "t".repeat(512)
        }).payload.text, "t".repeat(512));
        const level = OsdRequests.request({
            kind: "level",
            label: "l".repeat(65),
            value: 1,
            valueText: "v".repeat(33),
            hold: true
        });
        compare(level.held, true);
        compare(level.payload.label, "l".repeat(63) + "…");
        compare(level.payload.valueText, "v".repeat(31) + "…");
    }

    function test_invalidRequestsAreRejected(): void {
        const rejected = [null, [], "not an object",
            {},
            {
                text: " \n "
            },
            {
                text: "Ready",
                kind: "unknown"
            },
            {
                text: "Ready",
                key: " "
            },
            {
                text: "Ready",
                group: 12
            },
            {
                text: "Ready",
                icon: 12
            },
            {
                text: "Ready",
                monitor: 12
            },
            {
                text: "Ready",
                scrollDirection: "sideways"
            },
            {
                text: "Ready",
                hold: "true"
            },
            {
                text: "Ready",
                holdMs: "2000"
            },
            {
                text: "Ready",
                holdMs: 100
            },
            {
                text: "Ready",
                holdMs: 10001
            },
            {
                kind: "level",
                label: "Sync",
                value: "50"
            },
            {
                kind: "level",
                label: "Sync",
                value: Infinity
            },
            {
                kind: "level",
                label: "",
                value: 50
            },
            {
                kind: "level",
                label: "Sync",
                value: 50,
                valueText: 50
            }
        ];
        for (const value of rejected)
            compare(OsdRequests.request(value), null);
    }

    function test_eachOwnerWithholdsItsOwnKeys() {
        let owners = {};
        verify(!OsdRequests.withheld(owners, "audio-volume"));
        owners = OsdRequests.withholding(owners, "sound@DP-1", ["audio-volume", "audio-output"]);
        owners = OsdRequests.withholding(owners, "sound@DP-2", ["audio-volume"]);
        verify(OsdRequests.withheld(owners, "audio-output"));
        verify(!OsdRequests.withheld(owners, "backup"));
        verify(!OsdRequests.withheld(owners, ""));
        owners = OsdRequests.withholding(owners, "sound@DP-1", []);
        verify(!OsdRequests.withheld(owners, "audio-output"));
        verify(OsdRequests.withheld(owners, "audio-volume"));
        owners = OsdRequests.withholding(owners, "sound@DP-2", []);
        compare(Object.keys(owners).length, 0);
    }
}
