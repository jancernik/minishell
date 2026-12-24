pragma ComponentBehavior: Bound

import QtQuick

// A numeric input. Valid text is applied as it is typed. Invalid text is
// flagged and replaced by the current value when focus leaves. Up and Down
// step the value, ten steps with Shift. `displayScale` converts the stored
// value for display, for example 100 to show 0.2 as 20 %.
UiField {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property int decimals: 0
    property real displayScale: 1
    readonly property string valueText: format(value)

    signal valueModified(real value)

    function format(number: real): string {
        const shown = number * displayScale;
        return decimals > 0 ? shown.toFixed(decimals) : String(Math.round(shown));
    }

    // Returns the stored value for `input`, or NaN when it is not allowed.
    function parse(input: string): real {
        const trimmed = input.trim();
        const shown = Number(trimmed);
        if (trimmed === "" || !isFinite(shown))
            return NaN;
        const factor = Math.pow(10, decimals);
        if (Math.abs(shown * factor - Math.round(shown * factor)) > 1e-6)
            return NaN;
        const number = shown / displayScale;
        const epsilon = 1e-9 * Math.max(1, Math.abs(to - from));
        return number < from - epsilon || number > to + epsilon ? NaN : number;
    }

    function applyValue(number: real): void {
        const clamped = Math.max(from, Math.min(to, number));
        if (clamped === value)
            return;
        value = clamped;
        valueModified(clamped);
    }

    function showValue(): void {
        text = valueText;
        errorText = "";
    }

    function step(direction: int, large: bool): void {
        const size = stepSize * (large ? 10 : 1);
        const snapped = from + Math.round((value - from) / stepSize) * stepSize;
        applyValue(Number((snapped + direction * size).toFixed(10)));
        showValue();
    }

    implicitWidth: 80
    compact: true
    leftPadding: 8
    horizontalAlignment: TextInput.AlignHCenter
    inputMethodHints: Qt.ImhFormattedNumbersOnly
    font.features: ({
            "tnum": 1
        })
    font.pixelSize: 12
    font.weight: Font.DemiBold

    Component.onCompleted: showValue()
    onValueTextChanged: {
        if (!activeFocus)
            showValue();
    }
    onActiveFocusChanged: {
        if (!activeFocus)
            showValue();
    }
    onTextEdited: {
        const number = parse(text);
        if (isNaN(number)) {
            errorText = "Enter a value from " + format(from) + " to " + format(to);
            return;
        }
        errorText = "";
        applyValue(number);
    }

    Keys.onReturnPressed: showValue()
    Keys.onEnterPressed: showValue()
    Keys.onUpPressed: event => step(1, (event.modifiers & Qt.ShiftModifier) !== 0)
    Keys.onDownPressed: event => step(-1, (event.modifiers & Qt.ShiftModifier) !== 0)
}
