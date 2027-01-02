import QtTest
import "../modules/web/WebPanelLogic.js" as WebPanelLogic

TestCase {
    name: "WebPanelLogic"

    function test_panelAt_finds_the_site() {
        const panels = [
            {
                name: "home",
                url: "http://10.0.0.2:8123/board"
            },
            {
                name: "chat",
                url: "https://me:pw@Chat.example.com/a"
            },
            {
                name: "other",
                url: "https://chat.example.com/b"
            }
        ];
        compare(WebPanelLogic.panelAt(panels, "10.0.0.2"), "home");
        compare(WebPanelLogic.panelAt(panels, "chat.example.com"), "chat");
        compare(WebPanelLogic.panelAt(panels, "example.com"), "");
        compare(WebPanelLogic.panelAt(panels, "chat.example"), "");
        compare(WebPanelLogic.panelAt(panels, ""), "");
        compare(WebPanelLogic.panelAt([], "chat.example.com"), "");
    }

    function test_panelsShareABrowserByProfile() {
        const panels = [
            {
                name: "chat",
                profile: ""
            },
            {
                name: "side",
                profile: "chat"
            },
            {
                name: "home",
                profile: ""
            }
        ];
        compare(panels.map(WebPanelLogic.profileOf), ["chat", "chat", "home"]);
        compare(WebPanelLogic.profiles(panels), ["chat", "home"]);
    }

    // Chromium names an app window after the address it was started with.
    function test_windowsFindTheirPage() {
        compare(WebPanelLogic.appIdFor("https://web.Example.com"), "web.example.com__");
        compare(WebPanelLogic.appIdFor("http://10.0.0.2:8123/board/main?kiosk=1#top"), "10.0.0.2__board_main");
        compare(WebPanelLogic.appIdFor("https://me:secret@example.com/a:b"), "example.com__a_b");
        compare(WebPanelLogic.appIdFor("nonsense"), "");
        const pages = [
            {
                name: "root",
                url: "https://example.com/"
            },
            {
                name: "board",
                url: "https://example.com/board"
            }
        ];
        compare(WebPanelLogic.pageFor("chrome-example.com__board-Default", pages).name, "board");
        compare(WebPanelLogic.pageFor("chrome-example.com__-Default", pages).name, "root");
        compare(WebPanelLogic.pageFor("chrome-other.com__-Default", pages), null);
        compare(WebPanelLogic.pageFor("", pages), null);
    }

    function test_pageWindowsAreNamedAfterAnAddress() {
        verify(WebPanelLogic.isPageWindow("chrome-xn--mnchen-3ya.example__-Default"));
        verify(!WebPanelLogic.isPageWindow("chromium"));
        verify(!WebPanelLogic.isPageWindow(""));
    }

    function test_panelsTakeAPartOfTheScreen() {
        const size = WebPanelLogic.panelSize({
            width: 60,
            height: 75
        }, 2560, 1440, 37, 1);
        compare(size.width, 1536);
        compare(size.height, 1053);
        const whole = WebPanelLogic.panelSize({
            width: 100,
            height: 100
        }, 2561, 1440, 37, 1);
        compare(whole.width, 2561);
        compare(whole.height, 1403);
    }

    // Half pixels would blur the page.
    function test_centeredPanelsStartOnWholePixels() {
        for (let percent = 10; percent <= 100; percent++) {
            for (const length of [1403, 2560]) {
                const rest = length - WebPanelLogic.centeredLength(length, percent, 1);
                compare(rest % 2, 0, `${percent} % of ${length}`);
            }
            const start = (1600 - WebPanelLogic.centeredLength(1600, percent, 1.8)) / 2 * 1.8;
            fuzzyCompare(start, Math.round(start), 1e-6, `${percent} % at 1.8`);
        }
    }

    function test_wholeStepsAreWholeDisplayPixels() {
        const steps = [[1, 1], [2, 1], [1.5, 2], [1.25, 4], [1.8, 5], [1.6, 5], [4 / 3, 3], [16 / 15, 15], [1.175, 1]];
        for (const [scale, step] of steps)
            compare(WebPanelLogic.wholeStep(scale), step, String(scale));
    }

    function test_onlyTheAttachedSideIsNarrow() {
        for (const edge of ["top", "bottom", "left", "right"]) {
            const area = WebPanelLogic.pageArea(edge, 1000, 800, 1);
            const margins = {
                left: area.x,
                right: 1000 - area.x - area.width,
                top: area.y,
                bottom: 800 - area.y - area.height
            };
            for (const side of Object.keys(margins))
                compare(margins[side], side === edge ? WebPanelLogic.contactMargin : WebPanelLogic.margin, side);
        }
    }

    function test_pagesCoverWholeDisplayPixels() {
        for (const scale of [1, 1.25, 1.5, 1.6, 1.8, 2]) {
            for (const edge of ["top", "bottom", "left", "right"]) {
                for (let percent = 20; percent <= 100; percent += 7) {
                    const wanted = {
                        width: percent,
                        height: percent
                    };
                    const panel = WebPanelLogic.panelSize(wanted, 2880 / scale, 1800 / scale, 90 / scale, scale);
                    const area = WebPanelLogic.pageArea(edge, panel.width, panel.height, scale);
                    const name = `${percent} % at ${scale} on the ${edge}`;
                    compare(area.width % 1, 0, name);
                    compare(area.height % 1, 0, name);
                    for (const length of Object.values(area))
                        fuzzyCompare(length * scale, Math.round(length * scale), 1e-6, name);
                    const margins = {
                        left: area.x,
                        right: panel.width - area.x - area.width,
                        top: area.y,
                        bottom: panel.height - area.y - area.height
                    };
                    for (const side of Object.keys(margins)) {
                        const margin = side === edge ? WebPanelLogic.contactMargin : WebPanelLogic.margin;
                        const most = side === edge ? 1 : WebPanelLogic.wholeStep(scale) + 1;
                        verify(Math.abs(margins[side] - margin) <= most, `${name}: ${side} ${margins[side]}`);
                    }
                }
            }
        }
    }

    function test_quickEndsStopTheRestarts() {
        let failures = 0;
        const delays = [];
        for (let run = 0; run < 4; run++) {
            const next = WebPanelLogic.afterEnd(1000, failures);
            failures = next.failures;
            delays.push(next.delay);
        }
        compare(delays, [300, 2000, 5000, -1]);
        const steady = WebPanelLogic.afterEnd(WebPanelLogic.steadyAfter, failures);
        compare(steady.delay, 300);
        compare(steady.failures, 1);
    }

    function test_browsersAreNamedAfterTheirCommand() {
        compare(WebPanelLogic.browserName("chromium"), "Chromium");
        compare(WebPanelLogic.browserName("/usr/bin/google-chrome-stable"), "Google chrome");
        compare(WebPanelLogic.browserName("brave-browser"), "Brave");
    }
}
