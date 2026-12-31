import QtQuick
import QtTest
import "../services/NotificationLogic.js" as NotificationLogic

TestCase {
    name: "NotificationLogic"

    function test_plainTextIsEscaped() {
        compare(NotificationLogic.sanitizeBody("Tom & Jerry <3 > 2"), "Tom &amp; Jerry &lt;3 &gt; 2");
        compare(NotificationLogic.sanitizeBody("Mail from <ana@example.org>"), "Mail from &lt;ana@example.org&gt;");
        compare(NotificationLogic.sanitizeBody("a < b"), "a &lt; b");
    }

    function test_entitiesAreKept() {
        compare(NotificationLogic.sanitizeBody("&amp; &lt;b&gt; &#169; &#x263A; &nbsp;"), "&amp; &lt;b&gt; &#169; &#x263A; &nbsp;");
        compare(NotificationLogic.sanitizeBody("AT&T; R&D"), "AT&T; R&amp;D");
    }

    function test_browserSiteIsSplitFromTheBody() {
        compare(NotificationLogic.splitOrigin("<a href=\"https://web.whatsapp.com/\">web.whatsapp.com</a>\n\nTom: hi"), {
            origin: "web.whatsapp.com",
            body: "\nTom: hi"
        });
        compare(NotificationLogic.splitOrigin("<a href=\"http://localhost:3000/\">localhost:3000</a>"), {
            origin: "localhost:3000",
            body: ""
        });
        compare(NotificationLogic.splitOrigin("<a href=\"https://a.example/\">read this</a>\nmore"), {
            origin: "",
            body: "<a href=\"https://a.example/\">read this</a>\nmore"
        });
        compare(NotificationLogic.splitOrigin("<a href=\"https://b.example/\">a.example</a>\nmore").origin, "");
        compare(NotificationLogic.splitOrigin("see <a href=\"https://a.example/\">a.example</a>").origin, "");
    }

    function test_lineBreaksAreKeptAndBlankLinesDropped() {
        compare(NotificationLogic.sanitizeBody("one\ntwo\r\nthree"), "one<br>two<br>three");
        compare(NotificationLogic.sanitizeBody("\nsite\n\n \nmessage\n"), "site<br>message");
        compare(NotificationLogic.sanitizeBody("one<br/>two<BR>three"), "one<br>two<br>three");
    }

    function test_specificationTagsAreKept() {
        compare(NotificationLogic.sanitizeBody("<b>bold</b> <i>it</i> <u>under</u>"), "<b>bold</b> <i>it</i> <u>under</u>");
        compare(NotificationLogic.sanitizeBody("<strong>s</strong><em>e</em>"), "<b>s</b><i>e</i>");
        compare(NotificationLogic.sanitizeBody("<B class=\"x\">loud</B>"), "<b>loud</b>");
    }

    function test_otherTagsAreDropped() {
        compare(NotificationLogic.sanitizeBody("<span style=\"color:red\">red</span> <p>para</p>"), "red para");
        compare(NotificationLogic.sanitizeBody("<script>alert(1)</script>"), "alert(1)");
    }

    function test_unbalancedTagsAreClosed() {
        compare(NotificationLogic.sanitizeBody("<b>open <i>both"), "<b>open <i>both</i></b>");
        compare(NotificationLogic.sanitizeBody("stray</b> end"), "stray end");
        compare(NotificationLogic.sanitizeBody("<b>x <i>y</b> z</i>"), "<b>x <i>y</i></b> z");
    }

    function test_onlySafeLinkSchemesAreKept() {
        compare(NotificationLogic.sanitizeBody("<a href=\"https://example.org/?a=1&amp;b=2\">site</a>"), "<a href=\"https://example.org/?a=1&amp;b=2\">site</a>");
        compare(NotificationLogic.sanitizeBody("<a href='file:///home'>home</a>"), "<a href=\"file:///home\">home</a>");
        compare(NotificationLogic.sanitizeBody("<a href=\"javascript:alert(1)\">bad</a>"), "bad");
        compare(NotificationLogic.sanitizeBody("<a>bare</a>"), "bare");
    }

    function test_onlyLocalImagesAreShown() {
        compare(NotificationLogic.sanitizeBody("<img src=\"/tmp/a.png\" alt=\"A\"/>"), "<img src=\"file:///tmp/a.png\" alt=\"A\">");
        compare(NotificationLogic.sanitizeBody("<img src=\"file:///tmp/a.png\">"), "<img src=\"file:///tmp/a.png\" alt=\"\">");
        compare(NotificationLogic.sanitizeBody("<img src=\"https://example.org/a.png\" alt=\"Remote\">"), "Remote");
        compare(NotificationLogic.sanitizeBody("<img src=\"/tmp/a.png\" alt=\"x&quot; onload=&quot;y\">"), "<img src=\"file:///tmp/a.png\" alt=\"x&quot; onload=&quot;y\">");
    }

    function test_popupTimeoutFollowsUrgencyAndSender() {
        const defaults = {
            low: 4000,
            normal: 6000
        };
        compare(NotificationLogic.popupTimeout(NotificationLogic.Normal, -1, defaults), 6000);
        compare(NotificationLogic.popupTimeout(NotificationLogic.Low, -1, defaults), 4000);
        compare(NotificationLogic.popupTimeout(NotificationLogic.Normal, 3000, defaults), 3000);
        compare(NotificationLogic.popupTimeout(NotificationLogic.Normal, 0, defaults), 0);
        compare(NotificationLogic.popupTimeout(NotificationLogic.Critical, 3000, defaults), 0);
        compare(NotificationLogic.popupTimeout(NotificationLogic.Critical, -1, defaults), 0);
    }

    function test_progressReadsTheValueHint() {
        compare(NotificationLogic.progress({}), -1);
        compare(NotificationLogic.progress({
            value: 42
        }), 42);
        compare(NotificationLogic.progress({
            value: 140
        }), 100);
        compare(NotificationLogic.progress({
            value: "x"
        }), -1);
    }

    function test_senderSoundsComeFirst() {
        compare(NotificationLogic.soundCommand({}), null);
        compare(NotificationLogic.soundCommand({
            "sound-name": "message-new-instant"
        }), ["canberra-gtk-play", "-i", "message-new-instant"]);
        compare(NotificationLogic.soundCommand({
            "sound-file": "file:///tmp/a.oga",
            "sound-name": "bell"
        }), ["canberra-gtk-play", "-f", "/tmp/a.oga"]);
        compare(NotificationLogic.soundCommand({
            "sound-name": "bell",
            "suppress-sound": true
        }), null);
    }

    function test_fallbackSoundPlaysUnlessSuppressed() {
        const fallback = ["canberra-gtk-play", "-i", "bell"];
        compare(NotificationLogic.soundCommand({}, fallback), fallback);
        compare(NotificationLogic.soundCommand({
            "sound-name": "complete"
        }, fallback), ["canberra-gtk-play", "-i", "complete"]);
        compare(NotificationLogic.soundCommand({
            "suppress-sound": true
        }, fallback), null);
    }

    function test_soundSettingNamesACommand() {
        compare(NotificationLogic.settingSound("message", ""), ["canberra-gtk-play", "-i", "message-new-instant"]);
        compare(NotificationLogic.settingSound("file", "/tmp/a.oga"), ["canberra-gtk-play", "-f", "/tmp/a.oga"]);
        compare(NotificationLogic.settingSound("file", ""), null);
        compare(NotificationLogic.settingSound("none", "/tmp/a.oga"), null);
        compare(NotificationLogic.settingSound("unknown", ""), null);
    }

    function test_appWindowPrefersRecentFocus() {
        const clients = [
            {
                address: "0x1",
                class: "kitty",
                focusHistoryID: 3
            },
            {
                address: "0x2",
                class: "kitty",
                focusHistoryID: 1
            },
            {
                address: "0x3",
                class: "org.mozilla.firefox",
                initialClass: "firefox",
                focusHistoryID: 0
            }
        ];
        compare(NotificationLogic.appWindow(clients, ["kitty", "Kitty"]), "0x2");
        compare(NotificationLogic.appWindow(clients, ["", "Firefox"]), "0x3");
        compare(NotificationLogic.appWindow(clients, ["discord"]), "");
        compare(NotificationLogic.appWindow(clients, []), "");
    }

    function test_appWindowPrefersTheWindowOfTheSendingSite() {
        const clients = [
            {
                address: "0x1",
                class: "brave-browser",
                focusHistoryID: 0
            },
            {
                address: "0x2",
                class: "brave-chat.example.com__-Default",
                focusHistoryID: 2
            },
            {
                address: "0x3",
                class: "brave-chat.example.com__-Default",
                focusHistoryID: 1
            }
        ];
        const names = ["brave-browser", "Brave"];
        compare(NotificationLogic.appWindow(clients, names, "chat.example.com"), "0x3");
        compare(NotificationLogic.appWindow(clients, names, "https://Chat.example.com:443/"), "0x3");
        compare(NotificationLogic.appWindow(clients, names, "example.com"), "0x1");
        compare(NotificationLogic.appWindow(clients, names, ""), "0x1");
    }

    function test_groupFollowsNewest() {
        const groups = NotificationLogic.group([
            {
                appName: "Mail",
                time: 1
            },
            {
                appName: "Chat",
                desktopEntry: "chat",
                time: 3
            },
            {
                appName: "Mail",
                time: 2
            },
            {
                appName: "Chat app",
                desktopEntry: "Chat",
                time: 4
            }
        ]);
        compare(groups.map(group => group.key), ["chat", "mail"]);
        compare(groups[0].entries.map(entry => entry.time), [4, 3]);
        compare(groups[1].entries.map(entry => entry.time), [2, 1]);
    }

    function test_historyRoundTrip() {
        const entries = [
            {
                key: "a",
                serverId: 3,
                processId: 9,
                appName: "Mail",
                summary: "Old",
                body: "b",
                urgency: 1,
                image: "file:///tmp/a.png",
                time: 1
            },
            {
                key: "b",
                serverId: 4,
                appName: "Chat",
                summary: "New",
                urgency: 2,
                image: "image://qsimage/1",
                time: 2
            },
            {
                key: "c",
                summary: "Gone",
                isTransient: true,
                time: 3
            }
        ];
        const records = NotificationLogic.serialize(entries, 10);
        compare(records.map(record => record.key), ["b", "a"]);
        compare(records[0].image, "");
        compare(records[1].image, "file:///tmp/a.png");
        compare(NotificationLogic.serialize(entries, 1).length, 1);

        const restored = NotificationLogic.restore(JSON.stringify(records));
        compare(restored.length, 2);
        compare(restored[1].summary, "Old");
        compare(restored[1].processId, 9);
        compare(restored[0].urgency, 2);
    }

    function test_restoreSkipsBadInput() {
        compare(NotificationLogic.restore("not json"), []);
        compare(NotificationLogic.restore("{}"), []);
        compare(NotificationLogic.restore("[null, {\"key\": \"\"}, {\"key\": \"x\"}]"), []);
        compare(NotificationLogic.restore("[{\"key\": \"x\", \"time\": 5, \"urgency\": 9}]")[0].urgency, NotificationLogic.Normal);
    }

    function test_onlyFileUrlsAndAbsolutePathsAreLocal() {
        compare(NotificationLogic.localPath("file:///tmp/a%20b/logo.png"), "/tmp/a b/logo.png");
        compare(NotificationLogic.localPath("/usr/share/icons/x.png"), "/usr/share/icons/x.png");
        compare(NotificationLogic.localPath("firefox"), "");
        compare(NotificationLogic.localPath("image://icon/firefox"), "");
        compare(NotificationLogic.localPath("file:///bad%E0%A4%A"), "");
        compare(NotificationLogic.localPath(undefined), "");
    }

    function test_missingRecordFilesAreDropped() {
        const records = [
            {
                key: "a",
                appIcon: "file:///tmp/scoped/logo.png",
                image: "file:///home/u/pic.png"
            },
            {
                key: "b",
                appIcon: "firefox",
                image: "file:///tmp/scoped/logo.png"
            }
        ];
        compare(NotificationLogic.recordFiles(records), ["/tmp/scoped/logo.png", "/home/u/pic.png"]);
        const kept = NotificationLogic.withoutMissingFiles(records, ["/home/u/pic.png"]);
        compare(kept[0].appIcon, "");
        compare(kept[0].image, "file:///home/u/pic.png");
        compare(kept[1].appIcon, "firefox");
        compare(kept[1].image, "");
        compare(records[0].appIcon, "file:///tmp/scoped/logo.png");
    }

    function test_characterReferencesOutsideUnicodeAreReplaced() {
        compare(NotificationLogic.decodeEntities("&#65;&#x42;&#x10ffff;"), "AB\u{10ffff}");
        compare(NotificationLogic.decodeEntities("&#x110000;&#99999999;"), "\ufffd\ufffd");
        verify(NotificationLogic.sanitizeBody('<a href="https://x.org/&#99999999;">a</a> b').endsWith("</a> b"));
    }

    function test_builtInPropertyNamesAreOrdinaryText() {
        compare(NotificationLogic.sanitizeBody("a <constructor> b"), "a &lt;constructor&gt; b");
        const groups = NotificationLogic.group([
            {
                appName: "constructor",
                time: 1
            }
        ]);
        compare(groups.map(group => group.key), ["constructor"]);
        compare(groups[0].entries.length, 1);
    }

    function test_fileUrlsKeepSpecialCharactersInThePath() {
        const url = NotificationLogic.fileUrl("/tmp/a b#1%.png");
        compare(url, "file:///tmp/a%20b%231%25.png");
        compare(NotificationLogic.localPath(url), "/tmp/a b#1%.png");
    }

    function test_soundFilesMustBeLocalPaths() {
        const command = file => NotificationLogic.soundCommand({
                "sound-file": file
            }, null);
        compare(command("file:///a%20b.oga"), ["canberra-gtk-play", "-f", "/a b.oga"]);
        compare(command("https://example.org/a.oga"), null);
    }

    function test_agesTurnOverAtTheirUnit() {
        const minutes = count => NotificationLogic.age(0, count * 60000);
        compare([0, 1, 59, 60, 1439, 1440, 2880].map(minutes), ["now", "1m", "59m", "1h", "23h", "1d", "2d"]);
        compare(NotificationLogic.age(5000, 0), "now");
    }

    function test_strayTagsLeaveOnlyTheirText() {
        compare(NotificationLogic.sanitizeBody("a</b> b</img> c"), "a b c");
        compare(NotificationLogic.sanitizeBody("<b>a</i></b>"), "<b>a</b>");
    }

    function test_restoredRecordsKeepEveryField() {
        const record = {
            key: "1-2-3",
            serverId: 2,
            processId: 1,
            appName: "Mail",
            appIcon: "mail",
            desktopEntry: "org.example.Mail",
            origin: "example.org",
            summary: "Hello",
            body: "Text",
            urgency: NotificationLogic.Critical,
            image: "file:///tmp/a.png",
            time: 5,
            seen: false
        };
        compare(NotificationLogic.restore(JSON.stringify([record])), [record]);
        compare(NotificationLogic.serialize([record], 1), [record]);
        compare(NotificationLogic.serialize([record], -1), []);
        const bare = NotificationLogic.restore('[{"key":"k","time":1}]')[0];
        compare([bare.serverId, bare.processId, bare.appName, bare.image, bare.seen], [0, 0, "", "", true]);
    }

    function test_groupsSortEntriesNewestFirst() {
        const entry = (app, time) => ({
                    appName: app,
                    time
                });
        const groups = NotificationLogic.group([entry("a", 1), entry("b", 3), entry("a", 2)]);
        compare(groups.map(group => group.key), ["b", "a"]);
        compare(groups[1].entries.map(item => item.time), [2, 1]);
    }

    function test_groupsFollowAGivenOrderAndLeaveOutTheRest() {
        const entry = (key, app, time) => ({
                    key,
                    appName: app,
                    time
                });
        const entries = [entry("c", "Mail", 3), entry("b", "Chat", 2), entry("a", "Chat", 1), entry("new", "Chat", 4)];
        const groups = NotificationLogic.group(entries, ["a", "gone", "b", "c"]);
        compare(groups.map(group => group.key), ["chat", "mail"]);
        compare(groups[0].entries.map(item => item.key), ["a", "b"]);
        compare(NotificationLogic.group(entries, []), []);
    }

    function test_fullStacksKeepCriticalAndAnsweredPopups() {
        const popup = (name, urgency, replying) => ({
                    name,
                    urgency: urgency ?? NotificationLogic.Normal,
                    replying: replying ?? false
                });
        const critical = name => popup(name, NotificationLogic.Critical);
        const leaves = (popups, limit) => NotificationLogic.overflow(popups, limit).map(entry => entry.name);
        compare(leaves([popup("c"), popup("b"), popup("a")], 3), []);
        compare(leaves([popup("d"), popup("c"), popup("b"), popup("a")], 3), ["a"]);
        compare(leaves([popup("d"), popup("c"), popup("b"), critical("a")], 3), ["b"]);
        compare(leaves([popup("d"), popup("c"), popup("b"), popup("a", undefined, true)], 3), ["b"]);
        compare(leaves([critical("d"), critical("c"), critical("b"), critical("a")], 3), ["a"]);
        // The newest shows even in a stack full of critical ones.
        compare(leaves([popup("e"), critical("c"), critical("b"), critical("a")], 3), []);
    }

    function test_appWindowMatchesTheLastPartOfAClass() {
        const clients = [
            {
                class: "org.example.Mail",
                address: "0x1",
                focusHistoryID: 0
            }
        ];
        compare(NotificationLogic.appWindow(clients, ["mail"]), "0x1");
        compare(NotificationLogic.appWindow(clients, ["ail"]), "");
    }
}
