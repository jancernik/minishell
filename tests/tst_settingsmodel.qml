import QtQuick
import QtTest
import "../ui/settings/SettingsModel.js" as SettingsModel

TestCase {
    name: "SettingsModel"

    readonly property var pages: [
        {
            id: "bar",
            title: "Bar",
            sections: [
                {
                    id: "clock",
                    title: "Clock",
                    layout: "rows"
                },
                {
                    id: "status",
                    title: "Status icons",
                    layout: "rows"
                },
                {
                    id: "empty",
                    title: "Empty",
                    layout: "rows"
                }
            ]
        },
        {
            id: "motion",
            title: "Motion",
            sections: [
                {
                    id: "surfaces",
                    title: "Surfaces",
                    layout: "rows"
                }
            ]
        }
    ]

    function setting(path, page, section, extra = {}) {
        return Object.assign({
            path,
            page,
            section,
            title: path,
            group: "",
            keywords: "",
            card: "",
            dependsOn: [],
            order: 0
        }, extra);
    }

    function fixture() {
        return [setting("clock.show", "bar", "clock", {
                title: "Show clock",
                card: "clock",
                order: 10
            }), setting("clock.size", "bar", "clock", {
                title: "Size",
                card: "clock",
                dependsOn: ["clock.show"],
                order: 40
            }), setting("clock.format", "bar", "clock", {
                title: "Format",
                card: "clock",
                dependsOn: ["clock.show"],
                order: 20
            }), setting("indicators.network", "bar", "status", {
                title: "Network",
                keywords: "wifi"
            }), setting("indicators.bluetooth", "bar", "status", {
                title: "Bluetooth"
            }), setting("liquid.duration", "motion", "surfaces", {
                title: "Open and morph",
                keywords: "animation"
            })];
    }

    function paths(rows) {
        return rows.map(row => row.path);
    }

    function test_pageSectionsGroupCardsInOrder() {
        const sections = SettingsModel.pageSections(pages, fixture(), "bar");
        compare(sections.length, 2);
        compare(sections[0].title, "Clock");
        compare(sections[0].cards.length, 1);
        compare(paths(sections[0].cards[0].rows), ["clock.show", "clock.format", "clock.size"]);
        compare(sections[1].cards.length, 2);
        compare(paths(sections[1].rows), ["indicators.network", "indicators.bluetooth"]);
        compare(SettingsModel.pageSections(pages, fixture(), "missing").length, 0);
    }

    function test_cardsNamedLikeObjectProperties() {
        const settings = [setting("clock.show", "bar", "clock", {
                card: "constructor"
            }), setting("clock.format", "bar", "clock", {
                card: "__proto__"
            }), setting("clock.size", "bar", "clock", {
                card: "toString"
            })];
        const sections = SettingsModel.pageSections(pages, settings, "bar");
        compare(sections[0].cards.map(card => card.id), ["constructor", "__proto__", "toString"]);
        compare(paths(sections[0].rows), ["clock.show", "clock.format", "clock.size"]);
        compare(SettingsModel.search(pages, settings, "clock").total, 3);
    }

    function test_dependencyMetWhenAnyParentIsOn() {
        const values = {
            "indicators.volume": false,
            "indicators.microphone": true
        };
        const valueOf = path => values[path];
        const child = setting("indicators.percentage", "bar", "status", {
            dependsOn: ["indicators.volume", "indicators.microphone"]
        });
        verify(SettingsModel.dependencyMet(child, valueOf));
        values["indicators.microphone"] = false;
        verify(!SettingsModel.dependencyMet(child, valueOf));
        verify(SettingsModel.dependencyMet(setting("free", "bar", "status"), valueOf));
    }

    function test_searchMatchesEveryWord() {
        const result = SettingsModel.search(pages, fixture(), "  Bar   WIFI ");
        compare(result.total, 1);
        compare(result.sections.length, 1);
        compare(result.sections[0].title, "Bar · Status icons");
        compare(result.sections[0].layout, "rows");
        compare(paths(result.sections[0].rows), ["indicators.network"]);
    }

    function test_searchBringsParentsOfDependentMatches() {
        const result = SettingsModel.search(pages, fixture(), "size");
        compare(result.total, 1);
        compare(paths(result.sections[0].rows), ["clock.show", "clock.size"]);
        compare(result.sections[0].cards.length, 1);
    }

    function test_searchCountsPerPage() {
        const result = SettingsModel.search(pages, fixture(), "o");
        compare(result.counts.bar, 5);
        compare(result.counts.motion, 1);
        compare(result.total, 6);
    }

    function test_emptyAndUnmatchedSearch() {
        const empty = SettingsModel.search(pages, fixture(), "   ");
        compare(empty.sections.length, 0);
        compare(empty.total, 0);
        const none = SettingsModel.search(pages, fixture(), "nothing here");
        compare(none.sections.length, 0);
        compare(none.counts.bar, 0);
    }

    function test_entriesHaveASectionOfTheirOwn() {
        const collection = {
            title: "Panels",
            fields: [
                {
                    title: "Address"
                },
                {
                    title: "Edge"
                }
            ]
        };
        const webPages = [
            {
                id: "web",
                title: "Web panels",
                sections: [
                    {
                        id: "panels",
                        title: "Panels",
                        layout: "entries",
                        collection
                    }
                ]
            }
        ];
        const shown = SettingsModel.pageSections(webPages, [], "web");
        compare(shown.length, 1);
        compare(shown[0].collection, collection);
        const found = SettingsModel.search(webPages, [], "panel edge");
        compare(found.total, 1);
        compare(found.sections[0].layout, "entries");
        compare(SettingsModel.search(webPages, [], "clock").total, 0);
    }
}
