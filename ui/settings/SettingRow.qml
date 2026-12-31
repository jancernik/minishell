pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.services
import qs.ui.components
import "../../services/ConfigLogic.js" as ConfigLogic
import "SettingsModel.js" as SettingsModel

// One schema setting as a labeled row. The control follows the setting: a
// switch, segments for up to four options, a select for more, a slider with a
// number field, a color button, a font select, or a text field. Rows with
// unmet `dependsOn` settings are disabled.
UiControlRow {
    id: root

    required property string path
    // Drops the slider and narrows the controls, for tight places such as the
    // debug panel.
    property bool compact: false
    // Required for color settings.
    property SettingsColorPicker picker: null
    readonly property var setting: Config.setting(root.path)
    readonly property var value: Config.value(root.path, null)
    readonly property var options: root.setting?.enumValues ?? []
    readonly property var optionLabels: {
        const labels = root.setting?.optionLabels ?? [];
        return root.options.map((option, index) => String(labels[index] ?? option));
    }
    readonly property string kind: {
        const control = root.setting?.control ?? "";
        if (control === "enum")
            return root.options.length <= 4 ? "segmented" : "select";
        return control;
    }
    // The number field shows scaled values, so it needs fewer decimals.
    readonly property int shownDecimals: {
        const scaleDigits = Math.round(Math.log10(root.setting?.displayScale ?? 1));
        return Math.max(0, (root.setting?.decimals ?? 0) - scaleDigits);
    }
    readonly property bool dependencyMet: {
        return root.setting === null || SettingsModel.dependencyMet(root.setting, path => Config.value(path, false));
    }

    function store(next: var): void {
        Config.setValue(root.path, next);
    }

    function storeNumber(next: real): void {
        const decimals = root.setting.decimals;
        root.store(root.setting.type === "integer" ? Math.round(next) : Number(next.toFixed(decimals)));
    }

    title: root.setting?.title ?? root.path
    nested: (root.setting?.dependsOn.length ?? 0) > 0
    modified: Config.hasOverride(root.path)
    enabled: Config.canEdit && root.dependencyMet
    controlWidth: {
        switch (root.kind) {
        case "segmented":
            return root.compact ? 208 : 240;
        case "select":
            return root.compact ? 150 : 220;
        case "number":
            return root.compact ? 84 : 280;
        case "font":
        case "string":
            return 220;
        default:
            return -1;
        }
    }
    errorText: number.visible ? number.errorText : textField.errorText
    onResetRequested: Config.resetValue(root.path)

    UiSwitch {
        id: toggle
        visible: root.kind === "boolean"
        tokens: root.tokens
        text: root.title
        onToggled: root.store(checked)
    }

    UiSegmented {
        id: segments
        Layout.fillWidth: true
        visible: root.kind === "segmented"
        tokens: root.tokens
        model: root.optionLabels
        Accessible.name: root.title
        onActivated: index => root.store(root.options[index])
    }

    UiSelect {
        id: select
        Layout.fillWidth: true
        visible: root.kind === "select"
        tokens: root.tokens
        model: root.optionLabels
        Accessible.name: root.title
        onActivated: index => root.store(root.options[index])
    }

    UiSlider {
        id: slider
        Layout.fillWidth: true
        visible: root.kind === "number" && !root.compact
        tokens: root.tokens
        from: root.setting?.minimum ?? 0
        to: root.setting?.maximum ?? 1
        stepSize: root.setting?.step ?? 1
        Accessible.name: root.title
        onMoved: root.storeNumber(value)
    }

    UiNumberField {
        id: number
        Layout.fillWidth: root.compact
        Layout.preferredWidth: 84
        visible: root.kind === "number"
        tokens: root.tokens
        from: root.setting?.minimum ?? 0
        to: root.setting?.maximum ?? 100
        stepSize: root.setting?.step ?? 1
        decimals: root.shownDecimals
        displayScale: root.setting?.displayScale ?? 1
        suffix: root.setting?.unit ?? ""
        messageVisible: false
        Accessible.name: root.title
        onValueModified: next => root.storeNumber(next)
    }

    UiColorButton {
        id: colorButton
        visible: root.kind === "color"
        tokens: root.tokens
        text: root.title
        color: root.kind === "color" ? String(root.value) : "#000000"
        active: root.picker !== null && root.picker.visible && root.picker.path === root.path
        onClicked: root.picker?.edit(colorButton, root.path, root.title)
    }

    UiSelect {
        id: font
        Layout.fillWidth: true
        visible: root.kind === "font"
        tokens: root.tokens
        model: FontCatalog.families
        displayText: String(root.value ?? "")
        Accessible.name: root.title
        onActivated: index => root.store(FontCatalog.families[index])
    }

    UiField {
        id: textField
        Layout.fillWidth: true
        visible: root.kind === "string"
        tokens: root.tokens
        messageVisible: false
        Accessible.name: root.title
        onTextEdited: errorText = ""
        // Text that does not fit stays, so it can be put right.
        onEditingFinished: {
            const next = ConfigLogic.completedText(root.setting, text);
            if (next !== String(root.value ?? "") && !Config.setValue(root.path, next)) {
                errorText = `This takes ${ConfigLogic.expectation(root.setting)}`;
                return;
            }
            errorText = "";
            text = next;
        }
    }

    // The controls assign their own values when used, so the config value is
    // applied through Binding elements, which such assignments do not remove.
    Binding {
        target: toggle
        property: "checked"
        value: root.value === true
    }
    Binding {
        target: segments
        property: "currentIndex"
        value: root.options.indexOf(root.value)
    }
    Binding {
        target: select
        property: "currentIndex"
        value: root.options.indexOf(root.value)
    }
    Binding {
        target: slider
        property: "value"
        value: typeof root.value === "number" ? root.value : 0
        when: !slider.pressed
        // Keeps the control's own value while inactive instead of restoring an old one.
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: number
        property: "value"
        value: typeof root.value === "number" ? root.value : 0
    }
    Binding {
        target: font
        property: "currentIndex"
        value: FontCatalog.families.indexOf(root.value)
    }
    Binding {
        target: textField
        property: "text"
        value: String(root.value ?? "")
        when: !textField.activeFocus && !textField.hasError
        // Keeps the control's own value while inactive instead of restoring an old one.
        restoreMode: Binding.RestoreNone
    }
}
