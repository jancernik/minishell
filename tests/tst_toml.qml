import QtQuick
import QtTest
import "../services/Toml.js" as Toml

TestCase {
    name: "Toml"

    function parseError(source) {
        try {
            Toml.parse(source);
        } catch (error) {
            return String(error);
        }
        return "";
    }

    function test_quotedTableKeyContainingBracket() {
        const document = Toml.parse('["theme]palette"]\nvalue = 7\n');
        compare(document["theme]palette"].value, 7);
    }

    function test_specialPropertyNamesSurvive() {
        const document = Toml.parse('["__proto__"]\nvalue = 1\n[extras]\n"__proto__" = "kept"\n');
        verify(Object.prototype.hasOwnProperty.call(document, "__proto__"));
        compare(document["__proto__"].value, 1);
        verify(Object.prototype.hasOwnProperty.call(document.extras, "__proto__"));
        compare(document.extras["__proto__"], "kept");
        compare(JSON.parse(JSON.stringify(document))["__proto__"].value, 1);
    }

    function test_overflowingRadixNumbersAreRejected() {
        for (const [prefix, digit, count] of [["0x", "f", 300], ["0o", "7", 400], ["0b", "1", 1200]]) {
            const error = parseError(`large = ${prefix}${digit.repeat(count)}\n`);
            verify(error.includes("number must be finite."), error);
        }
    }

    function rows(table, build) {
        return Object.entries(table).map(([tag, cells]) => Object.assign({
                tag
            }, build(cells)));
    }

    function test_valuesParse_data() {
        return rows({
            "yes": ["true", true],
            "no": ["false", false],
            "integer": ["42", 42],
            "negative": ["-7", -7],
            "underscores": ["1_000", 1000],
            "float": ["0.25", 0.25],
            "exponent": ["5e-3", 0.005],
            "float with exponent": ["1.5e+2", 150],
            "hexadecimal": ["0x0Fa0", 4000],
            "octal": ["0o170", 120],
            "binary": ["0b1010", 10],
            "literal string": ["'C:\\new #1'", "C:\\new #1"],
            "hash in a string": ["\"#fff\" # white", "#fff"],
            "escaped quote": ["\"a \\\" # b\"", "a \" # b"],
            "escapes": ["\"\\b\\t\\n\\f\\r\\\\\"", "\b\t\n\f\r\\"],
            "short Unicode escape": ["\"<\\u00e9>\"", "<é>"],
            "long Unicode escape": ["\"<\\U0001F600>\"", "<😀>"],
            "last code point before the surrogates": ["\"\\ud7ff\"", "\ud7ff"],
            "tab in a string": ["\"a\tb\"", "a\tb"],
            "empty array": ["[ ]", []],
            "array with a trailing comma": ["[1, \"two\", [true], ]", [1, "two", [true]]]
        }, ([source, value]) => ({
                    source,
                    value
                }));
    }

    function test_valuesParse(data) {
        compare(Toml.parse(`key = ${data.source}`).key, data.value);
    }

    function test_keysAndTablesNest() {
        const lines = ["\ufeff# comment", "a.b = 1", "", "[ table . 'quoted.key' ] # comment", "c = 2", "[table]", "d = 3"];
        const document = Toml.parse(lines.join("\r\n"));
        compare(document.a.b, 1);
        compare(document.table["quoted.key"].c, 2);
        compare(document.table.d, 3);
    }

    function test_invalidDocumentsNameTheirLine_data() {
        return rows({
            "no assignment": [2, "key", "expected a key/value assignment"],
            "empty key": [2, "= 1", "empty key segment"],
            "empty quoted key": [2, "\"\" = 1", "empty key segment"],
            "trailing dot": [2, "a. = 1", "empty key segment"],
            "double dot": [2, "a..b = 1", "invalid bare key"],
            "two words": [2, "a b = 1", "unexpected text after key"],
            "missing value": [2, "a =", "missing value"],
            "bare word": [2, "a = maybe", "unsupported value maybe"],
            "leading zero": [2, "a = 012", "unsupported value 012"],
            "bad octal": [2, "a = 0o18", "unsupported value 0o18"],
            "overflow": [2, "a = 1e999", "number must be finite"],
            "text after value": [2, "a = 1 2", "unexpected text after value"],
            "unterminated string": [2, "a = \"b", "unterminated string"],
            "unterminated literal": [2, "a = 'b", "unterminated string"],
            "unknown escape": [2, "a = \"\\q\"", "invalid escape \\q"],
            "short escape": [2, "a = \"\\u12\"", "invalid Unicode escape"],
            "surrogate": [2, "a = \"\\ud800\"", "invalid Unicode code point"],
            "last surrogate": [2, "a = \"\\udfff\"", "invalid Unicode code point"],
            "past Unicode": [2, "a = \"\\U00110000\"", "invalid Unicode code point"],
            "control character": [2, "a = \"\u0001\"", "control character in string"],
            "multiline string": [2, "a = \"\"\"b\"\"\"", "multiline strings are not supported"],
            "array without comma": [2, "a = [1 2]", "expected a comma in array"],
            "unterminated array": [2, "a = [1,", "unterminated array"],
            "inline table": [2, "a = { b = 1 }", "inline tables are not supported"],
            "array table": [2, "[[a]]", "array tables are not supported"],
            "unclosed table": [2, "[a", "invalid table header"],
            "duplicate table": [3, "[a]\n[a]", "duplicate table a"],
            "duplicate key": [3, "a.b = 1\na.b = 2", "duplicate key a.b"],
            "value used as table": [3, "a = 1\n[a.b]", "table a.b conflicts with a value"],
            "array used as table": [3, "a = [1]\na.b = 1", "table a conflicts with a value"]
        }, ([line, source, message]) => ({
                    source: `\n${source}`,
                    message: `TOML line ${line}: ${message}`
                }));
    }

    function test_invalidDocumentsNameTheirLine(data) {
        const error = parseError(data.source);
        verify(error.includes(data.message), error);
    }

    function test_formattedValuesParseBack() {
        const text = "\u0001\u001f \"quoted\" back\\slash\b\t\n\f\r é";
        for (const value of [text, "", true, false, 0, -3, 0.1, 1e21, 1e-7, [1, "a", [false]], []])
            compare(Toml.parse(`key = ${Toml.formatValue(value)}`).key, value);
        for (const key of ["plain_key-1", "dotted.key", "é"])
            compare(Object.keys(Toml.parse(`${Toml.formatKey(key)} = 1`)), [key]);
        compare(Toml.formatValue("\u0001"), "\"\\u0001\"");
        compare(Toml.formatValue(-0), "0");
    }

    function test_unsupportedValuesAreNotFormatted() {
        for (const value of [Infinity, NaN, null, undefined]) {
            let error = "";
            try {
                Toml.formatValue(value);
            } catch (caught) {
                error = String(caught);
            }
            verify(error !== "", String(value));
        }
    }
}
