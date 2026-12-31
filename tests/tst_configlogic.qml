import QtQuick
import QtTest
import "../services/ConfigLogic.js" as ConfigLogic
import "../services/Toml.js" as Toml

TestCase {
    name: "ConfigLogic"

    function readSchema(): string {
        const request = new XMLHttpRequest();
        request.open("GET", Qt.resolvedUrl("../config/schema.json"), false);
        request.send();
        return request.responseText;
    }

    function setting(overrides) {
        return Object.assign({
            path: "a.b",
            type: "integer",
            format: "",
            enumValues: [],
            minimum: 0,
            maximum: 10,
            minimumLength: null,
            maximumLength: null,
            pattern: ""
        }, overrides ?? {});
    }

    // A valid schema around one setting, cat.value. `specification.ui` extends its x-ui.
    function schemaWith(specification) {
        return JSON.stringify({
            type: "object",
            "x-config-version": 1,
            required: ["version"],
            "x-ui": {
                pages: [
                    {
                        id: "p",
                        title: "P",
                        sections: [
                            {
                                id: "s",
                                title: "S"
                            }
                        ]
                    }
                ]
            },
            properties: {
                version: {
                    type: "integer",
                    const: 1,
                    default: 1
                },
                cat: {
                    type: "object",
                    properties: {
                        value: Object.assign({}, specification, {
                            "x-ui": Object.assign({
                                page: "p",
                                section: "s"
                            }, specification.ui)
                        })
                    }
                }
            }
        });
    }

    function schemaError(source): string {
        try {
            ConfigLogic.parseSchema(source, false);
        } catch (error) {
            return String(error);
        }
        return "";
    }

    function test_realSchemaParses() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        compare(schema.version, 1);
        verify(schema.settings.length > 50, schema.settings.length);
        verify(schema.pages.length > 0);
        verify(!schema.categories.some(category => category.id === "debug"));
        for (const entry of schema.settings) {
            verify(ConfigLogic.validateValue(entry, entry.defaultValue), entry.path);
            compare(schema.map[entry.path], entry);
        }
        const debug = ConfigLogic.parseSchema(readSchema(), true);
        verify(debug.categories.some(category => category.id === "debug"));
    }

    function test_defaultsRoundTripThroughToml() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        const text = ConfigLogic.serializedDocument({}, schema.settings, schema.categories, schema.version);
        verify(text.startsWith("# Minishell configuration."));
        const checked = ConfigLogic.checkedDocument(Toml.parse(text), schema.version, schema.settings);
        compare(checked.error, "");
        compare(checked.document, ConfigLogic.canonicalDocument({}, schema.settings, schema.version));
        const settings = schema.settings;
        const again = ConfigLogic.serializedDocument(checked.overrides, settings, schema.categories, schema.version);
        compare(again, text);
    }

    function test_serializationKeepsUnknownKeysAndOverrides() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        const overrides = {
            ui: {
                radius: 4,
                extra: "kept"
            },
            custom: {
                nested: {
                    flag: true
                }
            }
        };
        const text = ConfigLogic.serializedDocument(overrides, schema.settings, schema.categories, schema.version);
        const parsed = Toml.parse(text);
        compare(parsed.ui.radius, 4);
        compare(parsed.ui.extra, "kept");
        compare(parsed.custom.nested.flag, true);
    }

    function test_valuesMustFitTheirSetting() {
        verify(ConfigLogic.validateValue(setting(), 5));
        verify(ConfigLogic.validateValue(setting(), 0));
        verify(ConfigLogic.validateValue(setting(), 10));
        verify(!ConfigLogic.validateValue(setting(), -1));
        verify(!ConfigLogic.validateValue(setting(), 5.5));
        verify(!ConfigLogic.validateValue(setting(), 11));
        verify(!ConfigLogic.validateValue(setting(), "5"));
        verify(!ConfigLogic.validateValue(null, 5));
        verify(ConfigLogic.validateValue(setting({
            type: "number"
        }), 5.5));
        verify(!ConfigLogic.validateValue(setting({
            type: "number"
        }), Infinity));
        const color = setting({
            type: "string",
            format: "color",
            minimum: null,
            maximum: null
        });
        verify(ConfigLogic.validateValue(color, "#a0b1c2"));
        verify(ConfigLogic.validateValue(color, "#a0b1c2ff"));
        verify(!ConfigLogic.validateValue(color, "red"));
        const choice = setting({
            type: "string",
            enumValues: ["a", "b"],
            minimum: null,
            maximum: null
        });
        verify(ConfigLogic.validateValue(choice, "b"));
        verify(!ConfigLogic.validateValue(choice, "c"));
        const patterned = setting({
            type: "string",
            pattern: "^x+$",
            minimum: null,
            maximum: null,
            minimumLength: 2,
            maximumLength: 3
        });
        verify(ConfigLogic.validateValue(patterned, "xxx"));
        verify(!ConfigLogic.validateValue(patterned, "x"));
        verify(ConfigLogic.validateValue(patterned, "xx"));
        verify(!ConfigLogic.validateValue(patterned, "xxxx"));
        verify(!ConfigLogic.validateValue(patterned, "xy"));
    }

    function test_dottedPathEditsCreateAndPruneTables() {
        const object = {};
        ConfigLogic.assign(object, "a.b.c", 1);
        ConfigLogic.assign(object, "a.d", 2);
        compare(ConfigLogic.lookup(object, "a.b.c"), {
            found: true,
            value: 1
        });
        compare(ConfigLogic.lookup(object, "a.x").found, false);
        ConfigLogic.remove(object, "a.b.c");
        compare(object, {
            a: {
                d: 2
            }
        });
        ConfigLogic.remove(object, "a.d");
        compare(object, {});
        ConfigLogic.remove(object, "missing.path");
        compare(object, {});
    }

    function test_invalidOverridesNameTheirPath() {
        const settings = [setting()];
        compare(ConfigLogic.validateOverridesFor({
            a: {
                b: 3
            }
        }, settings), "");
        compare(ConfigLogic.validateOverridesFor({
            a: {
                b: 30
            }
        }, settings), "Invalid value for a.b. It takes a whole number from 0 to 10.");
        compare(ConfigLogic.validateOverridesFor({
            a: 1
        }, settings), "Invalid object for a.");
        compare(ConfigLogic.validateOverridesFor([], settings), "The configuration root must be a TOML table.");
    }

    function test_badValuesAreDroppedAndTheRestKept() {
        const settings = [setting(), setting({
                path: "a.c",
                type: "boolean"
            }), setting({
                path: "d.e"
            }), setting({
                path: "d.f"
            })];
        const values = {
            a: {
                b: 30,
                c: true,
                extra: "kept"
            },
            d: 5
        };
        const problems = ConfigLogic.overrideProblems(values, settings);
        compare(problems.map(problem => problem.path), ["a.b", "d"]);
        compare(ConfigLogic.validOverrides(values, settings), {
            a: {
                c: true,
                extra: "kept"
            }
        });
        compare(values.a.b, 30);
        const error = ConfigLogic.checkedDocument(Object.assign({
            version: 1
        }, values), 1, settings).error;
        verify(error.includes("a.b") && error.includes("Invalid object for d."), error);
    }

    function panelValues(panels: var): var {
        return {
            web: {
                panels: panels
            }
        };
    }

    function test_entriesAreAddedOnlyWhenTheyFit() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        const panels = schema.collections.find(collection => collection.path === "web.panels");
        const values = {
            web: {
                panels: {
                    chat: {
                        url: "https://chat.example"
                    }
                }
            }
        };
        const added = ConfigLogic.withEntry(values, panels, "side", {
            url: "https://side.example"
        });
        compare(ConfigLogic.entryNames(added, panels), ["chat", "side"]);
        compare(ConfigLogic.entryNames(values, panels), ["chat"]);
        compare(ConfigLogic.withEntry(values, panels, "chat", {
            url: "https://side.example"
        }), null);
        compare(ConfigLogic.withEntry(values, panels, "two words", {
            url: "https://side.example"
        }), null);
        compare(ConfigLogic.withEntry(values, panels, "side", {
            url: "side"
        }), null);
        compare(ConfigLogic.withEntry(values, panels, "side", {}), null);
    }

    function test_entriesAreRenamed() {
        const panels = ConfigLogic.parseSchema(readSchema(), false).collections[0];
        const values = {
            web: {
                browser: "chromium",
                panels: {
                    chat: {
                        url: "https://chat.example",
                        width: 40
                    },
                    side: {
                        url: "https://side.example",
                        profile: "work"
                    }
                }
            }
        };
        const renamed = ConfigLogic.withRenamedEntry(values, panels, "chat", "talk");
        compare(Object.keys(renamed.web.panels), ["talk", "side"]);
        compare(renamed.web.panels.talk, {
            url: "https://chat.example",
            width: 40,
            profile: "chat"
        });
        compare(renamed.web.browser, "chromium");
        compare(ConfigLogic.entryNames(values, panels), ["chat", "side"]);
        const other = ConfigLogic.withRenamedEntry(values, panels, "side", "low");
        compare(other.web.panels.low.profile, "work");
        compare(ConfigLogic.withRenamedEntry(values, panels, "chat", "side"), null);
        compare(ConfigLogic.withRenamedEntry(values, panels, "chat", "chat"), null);
        compare(ConfigLogic.withRenamedEntry(values, panels, "chat", "two words"), null);
        compare(ConfigLogic.withRenamedEntry(values, panels, "nothing", "talk"), null);
    }

    function test_entrySettingsAreFoundByPath() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        const setting = ConfigLogic.entrySettingAt(schema.collections, "web.panels.chat.width");
        compare(setting.path, "web.panels.chat.width");
        compare(setting.defaultValue, 60);
        verify(ConfigLogic.entrySettingAt(schema.collections, "web.panels.chat.url").required);
        compare(ConfigLogic.entrySettingAt(schema.collections, "web.panels.chat.nothing"), null);
        compare(ConfigLogic.entrySettingAt(schema.collections, "web.browser"), null);
    }

    function test_addressesAreCompleted() {
        const address = {
            format: "uri"
        };
        compare(ConfigLogic.completedText(address, " chat.example/a "), "https://chat.example/a");
        compare(ConfigLogic.completedText(address, "http://chat.example"), "http://chat.example");
        compare(ConfigLogic.completedText(address, "192.168.1.20:8123"), "http://192.168.1.20:8123");
        compare(ConfigLogic.completedText(address, "home.local/board"), "http://home.local/board");
        compare(ConfigLogic.completedText(address, "local.example"), "https://local.example");
        compare(ConfigLogic.completedText(address, "HTTPS://chat.example/A"), "https://chat.example/A");
        const query = "chat.example/?next=https://other.example";
        compare(ConfigLogic.completedText(address, query), "https://" + query);
        compare(ConfigLogic.completedText(address, ""), "");
        compare(ConfigLogic.completedText({
            format: ""
        }, " chromium "), "chromium");
    }

    function test_namedEntriesTakeTheirDefaults() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        const panels = schema.collections.find(collection => collection.path === "web.panels");
        const values = panelValues({
            chat: {
                url: "https://chat.example"
            },
            side: {
                url: "http://10.0.0.2:8123/board",
                edge: "left",
                width: 20,
                height: 100,
                preload: false,
                profile: "chat"
            }
        });
        compare(ConfigLogic.validateOverridesFor(values, schema.settings, schema.collections), "");
        const entries = ConfigLogic.collectionEntries(values, panels);
        compare(entries.map(entry => entry.name), ["chat", "side"]);
        compare(entries[0].edge, "top");
        compare(entries[0].preload, true);
        compare(entries[1].width, 20);
        compare(ConfigLogic.collectionEntries({}, panels), []);
    }

    function test_badEntriesAreNamedAndTheRestKept() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        const panels = schema.collections[0];
        const values = panelValues({
            good: {
                url: "https://good.example",
                edge: "middle"
            },
            "my app": {
                url: "https://app.example"
            },
            "dotted.name": {
                url: "https://dotted.example"
            },
            empty: {},
            address: {
                url: "example.com"
            },
            word: "text"
        });
        const problems = ConfigLogic.overrideProblems(values, schema.settings, schema.collections);
        compare(problems.map(problem => problem.path).sort(), ["web.panels.address.url", "web.panels.dotted.name", "web.panels.empty", "web.panels.good.edge", "web.panels.my app", "web.panels.word"]);
        const message = ConfigLogic.validateOverridesFor(values, schema.settings, schema.collections);
        verify(message.includes("web.panels.empty needs url."), message);
        verify(message.includes("It takes one of top, bottom, left, right."), message);
        const valid = ConfigLogic.validOverrides(values, schema.settings, schema.collections);
        const entries = ConfigLogic.collectionEntries(valid, panels);
        compare(entries.map(entry => entry.name), ["good"]);
        compare(entries[0].edge, "top");
        const listed = ConfigLogic.validateOverridesFor(panelValues([]), schema.settings, schema.collections);
        compare(listed, "Invalid object for web.panels.");
    }

    function test_writtenFileKeepsNamedEntries() {
        const schema = ConfigLogic.parseSchema(readSchema(), false);
        const write = values => {
            const {
                settings,
                categories,
                version,
                collections
            } = schema;
            return ConfigLogic.serializedDocument(values, settings, categories, version, collections);
        };
        const values = panelValues({
            chat: {
                url: "https://chat.example",
                custom: "kept"
            },
            home: {
                url: "https://home.example",
                width: 80
            }
        });
        const text = write(values);
        const parsed = Toml.parse(text);
        compare(parsed.web.panels.chat.custom, "kept");
        compare(parsed.web.panels.chat.width, 60);
        compare(parsed.web.panels.home.width, 80);
        compare(text.split("# Percent of the screen's width.").length, 2);
        compare(ConfigLogic.checkedDocument(parsed, schema.version, schema.settings, schema.collections).error, "");
        compare(write(parsed), text);
        const none = write({});
        verify(!none.includes("\n[web.panels"));
    }

    function test_entrySettingsNeedAKnownRequiredField() {
        const schema = JSON.parse(schemaWith({
            type: "integer",
            default: 1,
            minimum: 0,
            maximum: 2
        }));
        const entry = {
            type: "object",
            required: ["url"],
            properties: {
                url: {
                    type: "string",
                    format: "uri"
                }
            }
        };
        schema.properties.cat.properties.named = {
            type: "object",
            "x-ui": {
                page: "p",
                section: "s"
            },
            additionalProperties: entry
        };
        compare(ConfigLogic.parseSchema(JSON.stringify(schema), false).collections[0].fields[0].key, "url");
        entry.required = ["address"];
        let failed = false;
        try {
            ConfigLogic.parseSchema(JSON.stringify(schema), false);
        } catch (error) {
            failed = true;
        }
        verify(failed);
    }

    function test_schemasOfAnotherVersionAreIncompatible() {
        const candidate = {
            version: 2,
            settings: [setting()]
        };
        const values = b => ({
                    a: {
                        b
                    }
                });
        compare(ConfigLogic.schemaCompatibilityError(candidate, values(5), 2), "");
        verify(ConfigLogic.schemaCompatibilityError(candidate, values(50), 2).startsWith("Invalid value for a.b."));
        verify(ConfigLogic.schemaCompatibilityError(candidate, values(5), 3).includes("newer than supported"));
        verify(ConfigLogic.schemaCompatibilityError(candidate, values(5), 1).includes("No migration"));
    }

    function test_onlyTheCurrentConfigVersionLoads() {
        compare(ConfigLogic.migrateDocument({
            version: 1,
            a: 1
        }, 1), {
            version: 1,
            a: 1
        });
        const newer = ConfigLogic.checkedDocument({
            version: 2
        }, 1, []);
        verify(newer.error.includes("newer than supported"), newer.error);
        const older = ConfigLogic.checkedDocument({
            version: 1
        }, 2, []);
        verify(older.error.includes("No migration"), older.error);
        verify(ConfigLogic.checkedDocument({
            version: 0
        }, 1, []).error.includes("positive integer"));
    }

    function test_invalidSettingsAreRejected_data() {
        const number = {
            type: "number",
            default: 1,
            minimum: 0,
            maximum: 2
        };
        const text = {
            type: "string",
            default: "a"
        };
        const choice = {
            type: "string",
            default: "a",
            enum: ["a", "b"]
        };
        const table = {
            "no default": [
                {},
                {
                    default: undefined
                },
                "has no default"],
            "no type": [text,
                {
                    type: ""
                },
                "has no type"],
            "unknown type": [text,
                {
                    type: "array"
                },
                "type for cat.value is not supported"],
            "empty object": [
                {},
                {
                    type: "object",
                    properties: {}
                },
                "must contain settings"],
            "inverted range": [number,
                {
                    minimum: 5
                },
                "range for cat.value is invalid"],
            "half a range": [number,
                {
                    maximum: undefined
                },
                "range for cat.value is invalid"],
            "fractional integer range": [number,
                {
                    type: "integer",
                    maximum: 2.5
                },
                "must use integers"],
            "text as a bound": [number,
                {
                    minimum: "0"
                },
                "minimum for cat.value must be numeric"],
            "default outside the range": [number,
                {
                    default: 9
                },
                "default for cat.value is invalid"],
            "negative length": [text,
                {
                    minLength: -1
                },
                "minLength for cat.value is invalid"],
            "fractional length": [text,
                {
                    maxLength: 1.5
                },
                "maxLength for cat.value is invalid"],
            "inverted lengths": [text,
                {
                    minLength: 3,
                    maxLength: 2
                },
                "length range"],
            "empty enum": [text,
                {
                    enum: []
                },
                "must be a non-empty array"],
            "enum option of another type": [choice,
                {
                    enum: ["a", 2]
                },
                "enum option for cat.value is invalid"],
            "repeated enum option": [choice,
                {
                    enum: ["a", "a"]
                },
                "must be unique"],
            "color without a color control": [text,
                {
                    default: "#000000",
                    format: "color",
                    ui: {
                        control: "string"
                    }
                },
                "requires a color control"],
            "color control without the format": [text,
                {
                    default: "#000000",
                    ui: {
                        control: "color"
                    }
                },
                "requires color format"],
            "boolean control for text": [text,
                {
                    ui: {
                        control: "boolean"
                    }
                },
                "requires a boolean"],
            "number control for text": [text,
                {
                    ui: {
                        control: "number"
                    }
                },
                "requires a number"],
            "font control for a number": [number,
                {
                    ui: {
                        control: "font"
                    }
                },
                "requires a string"],
            "enum control without options": [text,
                {
                    ui: {
                        control: "enum"
                    }
                },
                "has no options"],
            "enum with another control": [choice,
                {
                    ui: {
                        control: "string"
                    }
                },
                "requires an enum control"],
            "unknown control": [text,
                {
                    ui: {
                        control: "dial"
                    }
                },
                "control for cat.value is not supported"],
            "option labels that do not match": [choice,
                {
                    ui: {
                        optionLabels: ["A"]
                    }
                },
                "do not match its enum"],
            "zero step": [number,
                {
                    ui: {
                        step: 0
                    }
                },
                "step for cat.value must be positive"],
            "zero display scale": [number,
                {
                    ui: {
                        displayScale: 0
                    }
                },
                "displayScale for cat.value must be positive"],
            "fractional decimals": [number,
                {
                    ui: {
                        decimals: 0.5
                    }
                },
                "non-negative integer"],
            "text as the order": [number,
                {
                    ui: {
                        order: "1"
                    }
                },
                "order for cat.value must be numeric"],
            "number as the unit": [number,
                {
                    ui: {
                        unit: 1
                    }
                },
                "unit for cat.value must be a string"],
            "unknown page": [text,
                {
                    ui: {
                        page: "nowhere"
                    }
                },
                "not placed"],
            "unknown section": [text,
                {
                    ui: {
                        section: "nowhere"
                    }
                },
                "not placed"],
            "dependency that is not a boolean": [text,
                {
                    ui: {
                        dependsOn: "cat.value"
                    }
                },
                "must be a boolean setting"]
        };
        return Object.entries(table).map(([tag, [base, change, message]]) => ({
                    tag,
                    specification: Object.assign({}, base, change),
                    message
                }));
    }

    function test_entriesDependOnABooleanSetting() {
        const schema = JSON.parse(readSchema());
        const panels = schema.properties.web.properties.panels;
        const parsed = ConfigLogic.parseSchema(JSON.stringify(schema), false).collections[0];
        compare(parsed.dependsOn, ["web.enabled"]);
        panels["x-ui"].dependsOn = "web.browser";
        const message = schemaError(JSON.stringify(schema));
        verify(message.includes("must be a boolean setting"), message);
    }

    function test_invalidSettingsAreRejected(data) {
        const message = schemaError(schemaWith(data.specification));
        verify(message.includes(data.message), message);
    }

    function test_invalidDocumentsAreRejected_data() {
        const page = {
            id: "p",
            title: "P",
            sections: [
                {
                    id: "s",
                    title: "S"
                }
            ]
        };
        const table = {
            "root that is not an object": [schema => schema.type = "array", "root must be an object"],
            "missing version": [schema => delete schema["x-config-version"], "must declare x-config-version"],
            "version zero": [schema => schema["x-config-version"] = 0, "must be a positive integer"],
            "version that is not pinned": [schema => schema.properties.version.const = 2, "does not match"],
            "version default that differs": [schema => schema.properties.version.default = 2, "does not match"],
            "version that is not an integer": [schema => schema.properties.version.type = "number", "does not match"],
            "version that is not required": [schema => schema.required = [], "does not match"],
            "unsafe category key": [schema => schema.properties["a.b"] = schema.properties.cat, "has an invalid key"],
            "unsafe setting key": [schema => schema.properties.cat.properties["a b"] = {}, "not a safe path segment"],
            "category that is not an object": [schema => schema.properties.cat.type = "string", "must be an object"],
            "empty category": [schema => schema.properties.cat.properties = {}, "must contain settings"],
            "text as the category order": [schema => schema.properties.cat["x-ui"] = {
                        order: "1"
                    }, "must be numeric"],
            "no pages": [schema => schema["x-ui"].pages = [], "must list the settings pages"],
            "page without a title": [schema => schema["x-ui"].pages = [Object.assign({}, page, {
                            title: undefined
                        })], "need a string id and title"],
            "page without sections": [schema => schema["x-ui"].pages = [Object.assign({}, page, {
                            sections: []
                        })], "must list sections"],
            "section without an id": [schema => delete schema["x-ui"].pages[0].sections[0].id, "Schema sections of page p"]
        };
        return Object.entries(table).map(([tag, [change, message]]) => ({
                    tag,
                    change,
                    message
                }));
    }

    function test_invalidDocumentsAreRejected(data) {
        const schema = JSON.parse(schemaWith({
            type: "boolean",
            default: true
        }));
        compare(schemaError(JSON.stringify(schema)), "");
        data.change(schema);
        const message = schemaError(JSON.stringify(schema));
        verify(message.includes(data.message), message);
    }

    function test_settingsSortByCategoryThenOrder() {
        const schema = JSON.parse(schemaWith({
            type: "boolean",
            default: true
        }));
        const setting = schema.properties.cat.properties.value;
        const ordered = order => Object.assign({}, setting, {
                "x-ui": {
                    page: "p",
                    section: "s",
                    order
                }
            });
        schema.properties.cat["x-ui"] = {
            order: 2
        };
        schema.properties.cat.properties = {
            late: ordered(5),
            early: ordered(1),
            unordered: setting
        };
        schema.properties.first = {
            type: "object",
            properties: {
                value: ordered(9)
            }
        };
        const parsed = ConfigLogic.parseSchema(JSON.stringify(schema), false);
        compare(parsed.categories.map(category => category.id), ["first", "cat"]);
        compare(parsed.settings.map(entry => entry.path), ["first.value", "cat.unordered", "cat.early", "cat.late"]);
    }

    function test_writtenFileDescribesEverySetting() {
        const schema = JSON.parse(schemaWith({
            type: "boolean",
            title: "Shown",
            description: "Whether it shows.",
            default: true
        }));
        schema.properties.cat.title = "Things";
        schema.properties.cat.description = "About things.";
        schema.properties.cat.properties.deep = {
            type: "object",
            properties: {
                size: Object.assign({}, schema.properties.cat.properties.value, {
                    type: "integer",
                    title: "Size",
                    description: "",
                    default: 2,
                    minimum: 0,
                    maximum: 3
                })
            }
        };
        const parsed = ConfigLogic.parseSchema(JSON.stringify(schema), false);
        const values = {
            stray: 1,
            cat: {
                extra: "kept",
                value: false,
                deep: {
                    size: 9
                }
            },
            zoo: {
                pen: {
                    cat: 1
                }
            }
        };
        const text = ConfigLogic.serializedDocument(values, parsed.settings, parsed.categories, parsed.version);
        const things = ["# Things", "# About things.", "[cat]", "# Shown", "# Whether it shows.", "value = false"];
        const deep = ["", "extra = \"kept\"", "", "[cat.deep]", "# Size", "size = 2"];
        const unknown = ["", "[zoo]", "", "[zoo.pen]", "cat = 1", ""];
        const expected = ["version = 1", "stray = 1", ""].concat(things, deep, unknown);
        compare(text.split("\n").slice(3), expected);
    }

    function test_commentsWrapAt88() {
        const lines = [];
        ConfigLogic.appendComment(lines, "word ".repeat(40) + "\n\nnext");
        verify(lines.every(line => line.length <= 88), JSON.stringify(lines));
        const exact = [];
        ConfigLogic.appendComment(exact, "x".repeat(80) + " 12345 6");
        compare(exact, [`# ${"x".repeat(80)} 12345`, "# 6"]);
        verify(lines.includes("#"));
        compare(lines[lines.length - 1], "# next");
    }
}
