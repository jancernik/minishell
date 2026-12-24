pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// Installed Nerd Fonts and the glyphs each one covers, read through fontconfig.
// An icon whose glyph is missing uses its built-in drawing.
Singleton {
    id: root

    readonly property string listError: "Could not list fonts with fontconfig. Icons use built-in drawings."
    readonly property string glyphError: "Could not check icon glyphs. Icons use built-in drawings."

    property var families: []
    property var coverage: ({})
    property var pending: []
    property string checking: ""
    property string error: ""
    property bool ready: false
    property int revision: 0
    // Answers cached by supports(), as { family: { glyph: supported } }. They are
    // filled in place, so a new answer notifies nothing.
    property var answers: ({})

    function installed(family: string): bool {
        return root.families.indexOf(family) !== -1;
    }

    function ensureCoverage(family: string): void {
        const known = root.coverage[family] !== undefined || root.pending.indexOf(family) !== -1;
        if (!root.installed(family) || known || root.checking === family)
            return;
        root.pending = root.pending.concat([family]);
        root.startNext();
    }

    function startNext(): void {
        if (root.checking !== "" || root.pending.length === 0)
            return;
        root.checking = root.pending[0];
        root.pending = root.pending.slice(1);
        glyphQuery.command = ["fc-match", "-f", "%{family}|%{charset}", root.checking];
        glyphQuery.running = true;
    }

    function recordCoverage(family: string, output: string): void {
        const separator = output.indexOf("|");
        const matched = output.slice(0, separator).split(",").map(name => name.trim());
        const matchesFamily = separator >= 0 && matched.indexOf(family) >= 0;
        const charset = matchesFamily ? output.slice(separator + 1).trim().split(/\s+/) : [];
        const ranges = charset.map(part => {
            const bounds = part.split("-");
            return [parseInt(bounds[0], 16), parseInt(bounds[bounds.length - 1], 16)];
        }).filter(range => Number.isFinite(range[0]) && Number.isFinite(range[1]));
        root.coverage = Object.assign({}, root.coverage, {
            [family]: ranges
        });
        delete root.answers[family];
        root.revision++;
    }

    function supports(family: string, glyph: string): bool {
        void root.revision;
        const ranges = root.coverage[family];
        if (!glyph || !ranges)
            return false;
        // Icons ask again whenever a glyph changes, and a coverage list has
        // hundreds of ranges, so answers are cached.
        const answers = root.answers[family] ?? (root.answers[family] = {});
        if (!(glyph in answers)) {
            const codepoint = glyph.codePointAt(0);
            answers[glyph] = ranges.some(range => codepoint >= range[0] && codepoint <= range[1]);
        }
        return answers[glyph];
    }

    Process {
        id: listFonts
        command: ["fc-list", "-f", "%{family}\n"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                // Each line lists a family and its aliases. The short NF, NFM and NFP
                // aliases repeat the full names, so they are dropped.
                const aliases = text.split("\n").reduce((all, line) => all.concat(line.split(",")), []);
                const isNerdFont = name => /Nerd Font/i.test(name) && !/\b(NF|NFM|NFP)\b/.test(name);
                const names = aliases.map(name => name.trim()).filter(isNerdFont);
                root.families = [...new Set(names)].sort((a, b) => a.localeCompare(b));
                root.ready = true;
                root.error = root.families.length ? "" : "No installed Nerd Fonts were found. Icons use built-in drawings.";
                root.ensureCoverage(UiPalette.iconFontFamily);
            }
        }
    }

    // Process.exited also passes a QProcess::ExitStatus, which has no QML type
    // information. A typed handler that takes only the exit code lints cleanly.
    Connections {
        target: listFonts

        function onExited(exitCode: int): void {
            if (exitCode !== 0) {
                root.ready = true;
                root.error = root.listError;
            }
        }
    }

    Timer {
        interval: 5000
        running: !root.ready
        onTriggered: {
            if (!root.ready) {
                root.ready = true;
                root.error = root.listError;
            }
        }
    }

    Timer {
        interval: 5000
        running: root.checking !== ""
        onTriggered: {
            if (root.checking === "")
                return;
            const family = root.checking;
            root.recordCoverage(family, "");
            root.error = root.glyphError;
            root.checking = "";
            glyphQuery.running = false;
            Qt.callLater(root.startNext);
        }
    }

    Process {
        id: glyphQuery
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.checking !== "")
                    root.recordCoverage(root.checking, text);
            }
        }
    }

    Connections {
        target: glyphQuery

        function onExited(exitCode: int): void {
            if (root.checking === "")
                return;
            if (exitCode !== 0 && root.coverage[root.checking] === undefined) {
                root.recordCoverage(root.checking, "");
                root.error = root.glyphError;
            }
            root.checking = "";
            Qt.callLater(root.startNext);
        }
    }

    onFamiliesChanged: root.ensureCoverage(UiPalette.iconFontFamily)
    Connections {
        target: UiPalette
        function onIconFontFamilyChanged(): void {
            root.ensureCoverage(UiPalette.iconFontFamily);
            root.revision++;
        }
    }
}
