pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.theme
import qs.ui.components
import "../../services/ConfigLogic.js" as ConfigLogic
import "SettingsModel.js" as SettingsModel

// The entries of a collection, such as the web panels: a row for each that opens to its
// settings, and one that adds another.
Column {
    id: root

    required property var section
    required property SettingsColorPicker picker
    property UiTokens tokens: UiPalette
    readonly property var collection: section.collection
    readonly property bool available: {
        return Config.canEdit && SettingsModel.dependencyMet(root.collection, path => Config.value(path, false));
    }
    readonly property var required: root.collection.fields.filter(field => field.required)

    // The entry that was just renamed, whose row stays open.
    property string renamed: ""

    // Why an entry cannot be called `name`, or empty.
    function nameProblem(name: string): string {
        if (name !== "" && !ConfigLogic.safeKey.test(name))
            return "Letters, digits, - and _, starting with a letter";
        return Config.entryNames(root.collection).includes(name) ? "This name is taken" : "";
    }

    spacing: 8

    UiExclusiveGroup {
        id: openRows
    }

    UiSectionTitle {
        width: parent.width
        tokens: root.tokens
        title: root.section.title
    }

    Column {
        width: parent.width
        spacing: UiMetrics.rowGap
        enabled: root.available

        // The rows below one that is added or removed slide into place.
        move: Transition {
            enabled: UiMetrics.animate

            UiNumberMotion {
                properties: "y"
                duration: UiMetrics.layoutDuration
            }
        }
        add: Transition {
            enabled: UiMetrics.animate

            UiNumberMotion {
                property: "opacity"
                from: 0
                to: 1
            }
        }

        Repeater {
            model: ScriptModel {
                values: Config.entryNames(root.collection)
            }

            delegate: UiDisclosureRow {
                id: entry

                required property string modelData
                readonly property string path: `${root.collection.path}.${entry.modelData}`

                width: root.width
                tokens: root.tokens
                group: openRows
                iconName: root.collection.icon
                title: entry.modelData
                detail: root.required.map(field => Config.value(`${entry.path}.${field.key}`, "")).join(" ")
                trailing: root.collection.entryDetail.replace("{name}", entry.modelData)
                onOpenChanged: confirm.clear()
                Component.onCompleted: {
                    if (root.renamed !== entry.modelData)
                        return;
                    root.renamed = "";
                    openRows.enter(entry);
                }
                Component.onDestruction: {
                    if (openRows.current === entry)
                        openRows.clear();
                }

                UiConfirm {
                    id: confirm
                    held: remove.hovered || remove.visualFocus
                }

                UiControlRow {
                    width: parent?.width ?? 0
                    tokens: root.tokens
                    title: "Name"
                    controlWidth: 220
                    enabled: Config.canEdit
                    errorText: entryName.errorText

                    UiField {
                        id: entryName

                        Layout.fillWidth: true
                        tokens: root.tokens
                        text: entry.modelData
                        messageVisible: false
                        Accessible.name: "Name"
                        onTextEdited: errorText = ""
                        // Text that does not fit stays, so it can be put right.
                        onEditingFinished: {
                            const next = text.trim();
                            if (next === "" || next === entry.modelData) {
                                text = entry.modelData;
                                return;
                            }
                            errorText = root.nameProblem(next);
                            if (errorText !== "")
                                return;
                            root.renamed = next;
                            Config.renameEntry(root.collection, entry.modelData, next);
                        }
                    }
                }

                Repeater {
                    model: root.collection.fields

                    SettingRow {
                        required property var modelData

                        width: parent?.width ?? 0
                        path: `${entry.path}.${modelData.key}`
                        picker: root.picker
                        tokens: root.tokens
                    }
                }

                UiButton {
                    id: remove

                    readonly property bool asking: confirm.pending !== ""

                    tokens: root.tokens
                    text: remove.asking ? `Remove ${root.collection.entryTitle}` : "Remove"
                    variant: remove.asking ? "danger" : "quiet"
                    available: Config.canEdit
                    Accessible.description: remove.asking ? `Click again to remove ${entry.modelData}` : ""
                    onClicked: {
                        if (confirm.ask("remove"))
                            Config.removeEntry(root.collection, entry.modelData);
                    }
                }
            }
        }

        UiDisclosureRow {
            id: addition

            // The fields without a default, by key.
            property var fields: ({})
            readonly property bool complete: {
                const missing = root.required.some(field => (addition.fields[field.key] ?? "") === "");
                return name.text.trim() !== "" && !missing;
            }
            property bool refused: false

            function add(): void {
                if (!addition.complete)
                    return;
                const values = {};
                for (const field of root.required)
                    values[field.key] = ConfigLogic.completedText(field, addition.fields[field.key]);
                addition.refused = !Config.addEntry(root.collection, name.text.trim(), values);
                if (!addition.refused)
                    openRows.clear();
            }

            width: parent.width
            tokens: root.tokens
            group: openRows
            compact: true
            enabled: Config.canEdit
            iconName: "plus"
            title: `Add ${root.collection.entryTitle}`
            onOpenChanged: {
                if (addition.open) {
                    name.forceActiveFocus();
                    return;
                }
                addition.refused = false;
                addition.fields = {};
                name.clear();
            }

            UiField {
                id: name

                width: parent.width
                tokens: root.tokens
                placeholderText: "Name"
                errorText: root.nameProblem(name.text.trim())
                Accessible.name: "Name"
                onAccepted: addition.add()
            }

            Repeater {
                model: root.required

                UiField {
                    id: value

                    required property var modelData

                    width: parent?.width ?? 0
                    tokens: root.tokens
                    placeholderText: value.modelData.title
                    errorText: {
                        const next = ConfigLogic.completedText(value.modelData, value.text);
                        const valid = !addition.refused || ConfigLogic.validateValue(value.modelData, next);
                        return valid ? "" : `This takes ${ConfigLogic.expectation(value.modelData)}`;
                    }
                    Accessible.name: value.modelData.title
                    onAccepted: addition.add()
                    onTextChanged: {
                        addition.refused = false;
                        addition.fields = Object.assign({}, addition.fields, {
                            [value.modelData.key]: value.text.trim()
                        });
                    }

                    Connections {
                        target: addition

                        function onOpenChanged(): void {
                            if (!addition.open)
                                value.clear();
                        }
                    }
                }
            }

            UiButton {
                tokens: root.tokens
                text: "Add"
                variant: "primary"
                available: addition.complete && name.errorText === ""
                onClicked: addition.add()
            }
        }
    }
}
