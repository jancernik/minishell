import QtQuick
import QtTest
import "../services/HyprlandLogic.js" as HyprlandLogic

TestCase {
    name: "HyprlandLogic"

    function client(workspace, fullscreen) {
        return {
            workspace: {
                id: workspace
            },
            fullscreen
        };
    }

    function monitor(name, active, special) {
        return {
            name,
            activeWorkspace: {
                id: active
            },
            specialWorkspace: {
                id: special ?? 0
            }
        };
    }

    function test_onlyFullscreenModeTwoCovers() {
        const covered = HyprlandLogic.coverage({
            clients: [client(1, 1), client(2, 2)],
            monitors: [monitor("DP-1", 1), monitor("DP-2", 2)]
        });
        compare(covered, {
            "DP-1": false,
            "DP-2": true
        });
    }

    function test_openSpecialWorkspaceCovers() {
        const covered = HyprlandLogic.coverage({
            clients: [client(-98, 2)],
            monitors: [monitor("DP-1", 1, -98), monitor("DP-2", 2)]
        });
        compare(covered, {
            "DP-1": true,
            "DP-2": false
        });
    }

    function test_unexpectedAnswersGiveNoCoverage() {
        compare(HyprlandLogic.coverage(null), null);
        compare(HyprlandLogic.coverage({
            clients: []
        }), null);
        compare(HyprlandLogic.coverage({
            clients: {},
            monitors: []
        }), null);
        compare(HyprlandLogic.coverage({
            clients: [null,
                {}
            ],
            monitors: [monitor("DP-1", 1)]
        }), {
            "DP-1": false
        });
    }

    function test_occupiedWorkspacesAreListedOnceWithoutSpecialOnes() {
        const on = id => ({
                    workspace: {
                        id
                    }
                });
        const special = {
            workspace: {
                name: "special:chat"
            }
        };
        compare(HyprlandLogic.occupied({
            clients: [on(4), on(1), on(4), on(-98), special, null]
        }), [1, 4]);
        compare(HyprlandLogic.occupied(null), []);
    }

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
        const windows = HyprlandLogic.windows({
            clients: [placed("0xa", 2, [2000, 600], [1000, 500])],
            monitors: [screen()]
        });
        compare(windows.length, 1);
        compare(windows[0].workspace, 2);
        compare([windows[0].x, windows[0].y, windows[0].width, windows[0].height], [0.5, 0.5, 0.5, 0.5]);
    }

    function test_usableAreaFollowsScaleAndRotation() {
        const area = HyprlandLogic.usableArea(screen({
            scale: 2,
            transform: 1,
            reserved: [0, 50, 0, 0]
        }));
        compare([area.x, area.y, area.width, area.height], [1000, 50, 550, 950]);
    }

    function test_windowsAreOrderedFromTheLowestUp() {
        const at = [1000, 100];
        const size = [100, 100];
        const windows = HyprlandLogic.windows({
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
        compare(HyprlandLogic.windows({
            clients: [special, grouped, elsewhere, null],
            monitors: [screen()]
        }), []);
        compare(HyprlandLogic.windows(null), []);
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
        compare(HyprlandLogic.workspaceAnimation(animations()), 'hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "easeInOutCubic", style = "slidevert" })');
    }

    function test_animationThatCannotBeRestoredIsLeftAlone() {
        compare(HyprlandLogic.workspaceAnimation(animations({
            enabled: false
        })), "");
        compare(HyprlandLogic.workspaceAnimation(animations({
            overridden: false
        })), "");
        compare(HyprlandLogic.workspaceAnimation(animations({
            style: 'slide" }) os.exit()'
        })), "");
        compare(HyprlandLogic.workspaceAnimation(null), "");
    }

    function test_instantSwitchGivesTheAnimationBackLater() {
        const code = HyprlandLogic.instantSwitch(4, "RESTORE");
        const off = code.indexOf("enabled = false");
        const focus = code.indexOf("workspace = 4");
        const restore = code.indexOf("hl.timer(function() RESTORE end");
        verify(off >= 0 && off < focus && focus < restore);
    }

    function test_onlyWorkspaceKeysOfThisShellAreRead() {
        compare(HyprlandLogic.workspaceKey("minishell-workspace:3"), 3);
        compare(HyprlandLogic.workspaceKey("minishell-workspace:0"), 0);
        compare(HyprlandLogic.workspaceKey("minishell-workspace:12"), 0);
        compare(HyprlandLogic.workspaceKey("other:3"), 0);
        compare(HyprlandLogic.workspaceKey(undefined), 0);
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
        const style = HyprlandLogic.windowStyle(options);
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
        const off = HyprlandLogic.windowStyle([option("decoration:blur:enabled", "bool", false), option("decoration:blur:size", "int", 5), option("decoration:blur:passes", "int", 3)]);
        compare(off.blur, 0);
        compare(off.contrast, 1);
        const none = HyprlandLogic.windowStyle(null);
        compare(none.borderWidth, 0);
        compare(none.activeBorder, "#00000000");
    }

    function test_theWindowUsedLastIsMarkedPerWorkspace() {
        const at = [1000, 100];
        const size = [100, 100];
        const windows = HyprlandLogic.windows({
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
}
