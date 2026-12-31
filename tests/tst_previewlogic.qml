import QtQuick
import QtTest
import "../modules/workspacePreview/services/PreviewLogic.js" as PreviewLogic

TestCase {
    name: "PreviewLogic"

    function placed(address, workspace, at, size, extra) {
        return Object.assign({
            address,
            title: address,
            workspace: {
                id: workspace
            },
            monitor: 0,
            at,
            size,
            focusHistoryID: 0
        }, extra ?? {});
    }

    function screen(extra) {
        return Object.assign({
            id: 0,
            x: 1000,
            y: 0,
            width: 2000,
            height: 1100,
            scale: 1,
            transform: 0,
            reserved: [0, 100, 0, 0]
        }, extra ?? {});
    }

    function test_windowsArePlacedWithinTheUsableArea() {
        const windows = PreviewLogic.windows({
            clients: [placed("0xa", 2, [2000, 600], [1000, 500])],
            monitors: [screen()]
        });
        compare(windows.length, 1);
        compare(windows[0].workspace, 2);
        compare([windows[0].x, windows[0].y, windows[0].width, windows[0].height], [0.5, 0.5, 0.5, 0.5]);
    }

    function test_usableAreaFollowsScaleAndRotation() {
        const area = PreviewLogic.usableArea(screen({
            scale: 2,
            transform: 1,
            reserved: [0, 50, 0, 0]
        }));
        compare([area.x, area.y, area.width, area.height], [1000, 50, 550, 950]);
    }

    function test_windowsAreOrderedFromTheLowestUp() {
        const at = [1000, 100];
        const size = [100, 100];
        const windows = PreviewLogic.windows({
            clients: [placed("full", 1, at, size, {
                    fullscreen: 2,
                    focusHistoryID: 5
                }), placed("floating", 1, at, size, {
                    floating: true,
                    focusHistoryID: 4
                }), placed("recent", 1, at, size), placed("older", 1, at, size, {
                    focusHistoryID: 3
                })],
            monitors: [screen()]
        });
        compare(windows.map(window => window.address), ["older", "recent", "floating", "full"]);
    }

    function test_windowsTooSmallForAPictureAreLeftOut_data() {
        return [
            {
                tag: "negative",
                size: [-13, -13],
                listed: false
            },
            {
                tag: "no size",
                size: [0, 0],
                listed: false
            },
            {
                tag: "negative on one side",
                size: [900, -8],
                listed: false
            },
            {
                tag: "just below the limit",
                size: [900, 47],
                listed: false
            },
            {
                tag: "at the limit",
                size: [48, 48],
                listed: true
            }
        ];
    }

    function test_windowsTooSmallForAPictureAreLeftOut(data) {
        const state = {
            monitors: [
                {
                    id: 0,
                    x: 0,
                    y: 0,
                    width: 1000,
                    height: 1000
                }
            ],
            clients: [
                {
                    address: "0x1",
                    monitor: 0,
                    workspace: {
                        id: 1
                    },
                    at: [0, 0],
                    size: data.size,
                    focusHistoryID: 0
                }
            ]
        };
        compare(PreviewLogic.windows(state).length, data.listed ? 1 : 0);
    }

    function test_hiddenAndSpecialWindowsAreLeftOut() {
        const at = [1000, 100];
        const size = [100, 100];
        const special = placed("special", 1, at, size, {
            workspace: {
                name: "special:chat"
            }
        });
        const grouped = placed("grouped", 1, at, size, {
            hidden: true
        });
        const elsewhere = placed("elsewhere", 1, at, size, {
            monitor: 7
        });
        compare(PreviewLogic.windows({
            clients: [special, grouped, elsewhere, null],
            monitors: [screen()]
        }), []);
        compare(PreviewLogic.windows(null), []);
    }

    function animations(values) {
        return [[Object.assign({
                    name: "workspaces",
                    overridden: true,
                    enabled: true,
                    speed: 3,
                    bezier: "easeInOutCubic",
                    style: "slidevert"
                }, values ?? {})], []];
    }

    function test_workspaceAnimationIsWrittenAsItIsSet() {
        compare(PreviewLogic.workspaceAnimation(animations()), {
            off: 'hl.animation({ leaf = "workspaces", enabled = false })',
            restore: 'hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "easeInOutCubic", style = "slidevert" })'
        });
    }

    function test_sidesSetOnTheirOwnAreTurnedOffToo() {
        const answer = animations();
        const side = (name, extra) => Object.assign({}, answer[0].find(entry => entry.name === "workspaces"), {
                name
            }, extra);
        answer[0].push(side("workspacesIn", {
            speed: 5
        }), side("workspacesOut", {
            overridden: false
        }));
        const animation = PreviewLogic.workspaceAnimation(answer);
        verify(animation.off.includes('leaf = "workspacesIn", enabled = false'));
        verify(animation.restore.includes('leaf = "workspacesIn", enabled = true, speed = 5'));
        verify(!animation.off.includes("workspacesOut"));
    }

    function test_animationThatCannotBeRestoredIsLeftAlone_data() {
        return [
            {
                tag: "off",
                change: {
                    enabled: false
                }
            },
            {
                tag: "inherited",
                change: {
                    overridden: false
                }
            },
            {
                tag: "style",
                change: {
                    style: 'slide" }) os.exit()'
                }
            },
            {
                tag: "curve",
                change: {
                    bezier: "spring:easy"
                }
            },
            {
                tag: "speed",
                change: {
                    speed: 0
                }
            }
        ];
    }

    function test_animationThatCannotBeRestoredIsLeftAlone(data) {
        compare(PreviewLogic.workspaceAnimation(animations(data.change)), null);
    }

    function test_unknownAnimationIsLeftAlone() {
        compare(PreviewLogic.workspaceAnimation(null), null);
    }

    function test_instantSwitchGivesTheAnimationBackLater() {
        const code = PreviewLogic.instantSwitch(4, {
            off: "OFF",
            restore: "RESTORE"
        });
        compare(code, 'OFF hl.dispatch(hl.dsp.focus({ workspace = 4 })) hl.timer(function() RESTORE end, { timeout = 60, type = "oneshot" })');
    }

    function test_windowsAreMeasuredFromEveryReservedEdge() {
        const windows = PreviewLogic.windows({
            clients: [placed("0xa", 2, [1100, 300], [450, 450])],
            monitors: [screen({
                    y: 100,
                    reserved: [100, 100, 100, 100]
                })]
        });
        compare([windows[0].x, windows[0].y], [0, 100 / 900]);
        compare([windows[0].width, windows[0].height], [0.25, 0.5]);
    }

    function test_unmappedAndHiddenWindowsAreLeftOut() {
        const at = [1000, 100];
        const size = [100, 100];
        const windows = PreviewLogic.windows({
            clients: [placed("a", 1, at, size, {
                    mapped: false
                }), placed("b", 1, at, size, {
                    hidden: true
                }), placed("c", 1, at, size)],
            monitors: [screen()]
        });
        compare(windows.map(window => window.address), ["c"]);
    }

    function test_maximizedWindowIsAboveFloatingOnes() {
        const at = [1000, 100];
        const size = [100, 100];
        const windows = PreviewLogic.windows({
            clients: [placed("max", 1, at, size, {
                    fullscreen: 1,
                    focusHistoryID: 3
                }), placed("float", 1, at, size, {
                    floating: true
                }), placed("tile", 1, at, size)],
            monitors: [screen()]
        });
        compare(windows.map(window => window.address), ["tile", "float", "max"]);
        verify(!windows[2].fullscreen);
    }

    // windowStyle() reads its values by these names.
    function test_everyStyleOptionIsRead() {
        const names = PreviewLogic.styleOptions;
        for (const name of ["rounding", "blur:enabled", "blur:size", "blur:passes", "blur:contrast"])
            verify(names.includes("decoration:" + name), name);
        for (const name of ["border_size", "col.active_border", "col.inactive_border"])
            verify(names.includes("general:" + name), name);
    }

    function test_onlyWorkspaceKeysOfThisShellAreRead() {
        compare(PreviewLogic.workspaceKey("minishell-workspace:3"), 3);
        compare(PreviewLogic.workspaceKey("minishell-workspace:0"), 0);
        compare(PreviewLogic.workspaceKey("minishell-workspace:12"), 0);
        compare(PreviewLogic.workspaceKey("other:3"), 0);
        compare(PreviewLogic.workspaceKey(undefined), 0);
    }

    function option(name, type, value) {
        const answer = {
            option: name
        };
        answer[type] = value;
        return answer;
    }

    function test_windowStyleFollowsTheOptions() {
        const options = [];
        options.push(option("decoration:rounding", "int", 8));
        options.push(option("general:border_size", "int", 3));
        options.push(option("general:col.active_border", "gradient", "55eeeeee 0deg"));
        options.push(option("general:col.inactive_border", "gradient", "ffffff 0deg"));
        options.push(option("decoration:blur:enabled", "bool", true));
        options.push(option("decoration:blur:size", "int", 5));
        options.push(option("decoration:blur:passes", "int", 3));
        options.push(option("decoration:blur:contrast", "float", 0.9));
        const style = PreviewLogic.windowStyle(options);
        compare(style, {
            rounding: 8,
            borderWidth: 3,
            activeBorder: "#55eeeeee",
            inactiveBorder: "#00ffffff",
            blur: 20,
            contrast: 0.9
        });
    }

    function test_windowStyleWithoutBlurOrAnswers() {
        const off = PreviewLogic.windowStyle([option("decoration:blur:enabled", "bool", false), option("decoration:blur:size", "int", 5), option("decoration:blur:contrast", "float", 0.5)]);
        compare(off.blur, 0);
        compare(off.contrast, 1);
        const none = PreviewLogic.windowStyle(null);
        compare(none.borderWidth, 0);
        compare(none.activeBorder, "#00000000");
    }

    function test_theWindowUsedLastIsMarkedPerWorkspace() {
        const at = [1000, 100];
        const size = [100, 100];
        const windows = PreviewLogic.windows({
            clients: [placed("a", 1, at, size, {
                    focusHistoryID: 4
                }), placed("b", 1, at, size, {
                    focusHistoryID: 2,
                    floating: true
                }), placed("c", 2, at, size, {
                    focusHistoryID: 9
                })],
            monitors: [screen()]
        });
        compare(windows.filter(window => window.latest).map(window => window.address).sort(), ["b", "c"]);
    }

    function test_windowsOnAnActiveWorkspaceAreShown() {
        const at = [1000, 100];
        const size = [100, 100];
        const windows = PreviewLogic.windows({
            clients: [placed("a", 1, at, size), placed("b", 2, at, size)],
            monitors: [screen({
                    activeWorkspace: {
                        id: 2
                    }
                })]
        });
        compare(windows.filter(window => window.shown).map(window => window.address), ["b"]);
    }

    function test_wakingNamesEveryWindow() {
        verify(PreviewLogic.wakeWindows(["0x1a", "0x2b"]).includes('ipairs({ "0x1a", "0x2b" })'));
    }

    function test_wakingLeavesOutAnythingButAddresses() {
        const code = PreviewLogic.wakeWindows(['0x1" })', "0x2b", undefined, "window"]);
        verify(code.includes('ipairs({ "0x2b" })'));
        compare(PreviewLogic.wakeWindows(["window", null]), "");
        compare(PreviewLogic.wakeWindows([]), "");
    }

    // A state with floating windows of these sizes, the one used last first.
    function stateWithSizes(sizes: var, scale: real): var {
        return {
            monitors: [
                {
                    id: 0,
                    name: "DP-1",
                    x: 0,
                    y: 0,
                    width: 2560,
                    height: 1440,
                    scale: scale,
                    activeWorkspace: {
                        id: 1
                    }
                }
            ],
            clients: sizes.map((size, index) => ({
                        address: "0x" + index.toString(16),
                        at: [0, 0],
                        size: size,
                        monitor: 0,
                        floating: true,
                        focusHistoryID: index,
                        workspace: {
                            id: 1
                        }
                    }))
        };
    }

    function test_picturesAreLimited_data() {
        const many = (count, size) => new Array(count).fill(size);
        return [
            {
                tag: "an ordinary desktop",
                sizes: many(20, [2560, 1440]),
                scale: 1,
                pictures: 20
            },
            {
                tag: "very many large windows",
                sizes: many(1000, [2560, 1440]),
                scale: 1,
                pictures: 27
            },
            {
                tag: "very many small windows",
                sizes: many(1000, [60, 60]),
                scale: 1,
                pictures: 100
            },
            {
                tag: "a scaled monitor has more pixels",
                sizes: many(1000, [2560, 1440]),
                scale: 2,
                pictures: 6
            },
            {
                tag: "a gigantic window among others",
                sizes: [[200000, 200000], [800, 600]],
                scale: 1,
                pictures: 1
            },
            {
                tag: "a window longer than a picture can be",
                sizes: [[17000, 100], [16000, 100]],
                scale: 1,
                pictures: 1
            }
        ];
    }

    function test_picturesAreLimited(data) {
        const windows = PreviewLogic.windows(stateWithSizes(data.sizes, data.scale));
        compare(windows.length, data.sizes.length);
        compare(windows.filter(window => window.pictured).length, data.pictures);
    }

    function test_theWindowsUsedLastGetThePictures() {
        const windows = PreviewLogic.windows(stateWithSizes(new Array(40).fill([2560, 1440]), 1));
        const pictured = windows.filter(window => window.pictured).map(window => Number(window.address));
        compare(Math.max(...pictured), 26);
    }

    function test_noWorkspaceAnimationWhileAllAreOff() {
        const answer = [[
                {
                    name: "workspaces",
                    overridden: true,
                    enabled: true,
                    speed: 3,
                    bezier: "ease",
                    style: "slide"
                }
            ]];
        const all = on => [
                {
                    option: "animations:enabled",
                    bool: on
                }
            ];
        verify(PreviewLogic.styleOptions.includes("animations:enabled"));
        verify(PreviewLogic.workspaceAnimation(answer, all(true)) !== null);
        verify(PreviewLogic.workspaceAnimation(answer) !== null);
        compare(PreviewLogic.workspaceAnimation(answer, all(false)), null);
    }

    function test_holdersGiveBackOnlyTheirOwn() {
        let holders = PreviewLogic.holders([], "a", true);
        holders = PreviewLogic.holders(holders, "b", true);
        holders = PreviewLogic.holders(holders, "b", true);
        compare(holders, ["a", "b"]);
        compare(PreviewLogic.holders(holders, "a", false), ["b"]);
        compare(PreviewLogic.holders(["b"], "a", false), ["b"]);
        compare(PreviewLogic.holders(["b"], "b", false), []);
    }
}
