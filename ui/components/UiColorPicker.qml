pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.theme
import "ColorFormat.js" as ColorFormat

// Color editor attached to the control that opened it. Every change is
// emitted through `edited` right away.
UiPopover {
    id: root

    property string title: ""
    property color value: "#000000"
    property real hue: 0
    property real saturation: 0
    property real brightness: 0
    property real alpha: 1

    signal edited(string value)

    // Closes the picker when it is already open for `anchor`, otherwise opens it.
    function toggleFor(anchor: Item, current: color, heading: string): void {
        if (visible && anchorItem === anchor)
            close();
        else
            openFor(anchor, current, heading);
    }

    function openFor(anchor: Item, current: color, heading: string): void {
        anchorItem = anchor;
        title = heading;
        load(current);
        open();
    }

    // Grays report no hue, so the last hue is kept for them.
    function load(current: color): void {
        if (current.hsvSaturation > 0)
            hue = current.hsvHue;
        saturation = current.hsvSaturation;
        brightness = current.hsvValue;
        alpha = current.a;
        value = current;
    }

    function applyHsva(): void {
        value = Qt.hsva(hue, saturation, brightness, alpha);
        edited(ColorFormat.format(value));
    }

    function applyText(text: string): bool {
        const normalized = ColorFormat.normalize(text);
        if (normalized === "")
            return false;
        load(Qt.color(normalized));
        edited(normalized);
        return true;
    }

    width: 272
    padding: 14

    contentItem: ColumnLayout {
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            UiText {
                Layout.fillWidth: true
                tokens: root.tokens
                variant: "title"
                text: root.title
            }
            UiIconButton {
                objectName: "picker-close"
                compact: true
                tokens: root.tokens
                variant: "quiet"
                iconName: "close"
                accessibleLabel: "Close color picker"
                onClicked: root.close()
            }
        }

        Item {
            id: field
            objectName: "picker-field"
            Layout.fillWidth: true
            Layout.preferredHeight: 150
            activeFocusOnTab: true

            // Set while focus came from the pointer, so the ring shows only for
            // keyboard focus.
            property bool pointerFocus: false

            onActiveFocusChanged: {
                if (!activeFocus)
                    pointerFocus = false;
            }
            Accessible.role: Accessible.Slider
            Accessible.name: "Saturation and brightness"

            function pick(x: real, y: real): void {
                root.saturation = Math.max(0, Math.min(1, x / width));
                root.brightness = 1 - Math.max(0, Math.min(1, y / height));
                root.applyHsva();
            }

            Keys.onPressed: event => {
                const step = event.modifiers & Qt.ShiftModifier ? 0.1 : 0.02;
                const dx = event.key === Qt.Key_Right ? step : event.key === Qt.Key_Left ? -step : 0;
                const dy = event.key === Qt.Key_Up ? step : event.key === Qt.Key_Down ? -step : 0;
                if (dx === 0 && dy === 0)
                    return;
                root.saturation = Math.max(0, Math.min(1, root.saturation + dx));
                root.brightness = Math.max(0, Math.min(1, root.brightness + dy));
                root.applyHsva();
                event.accepted = true;
            }

            // Painted square on one canvas, then rounded by covering the corners,
            // so the stacked gradients share a single antialiased edge.
            Canvas {
                id: fieldFill
                anchors.fill: parent

                onPaint: {
                    const context = getContext("2d");
                    const radius = UiMetrics.radius;
                    context.reset();
                    context.fillStyle = Qt.hsva(root.hue, 1, 1, 1);
                    context.fillRect(0, 0, width, height);
                    const white = context.createLinearGradient(0, 0, width, 0);
                    white.addColorStop(0, "#ffffffff");
                    white.addColorStop(1, "#00ffffff");
                    context.fillStyle = white;
                    context.fillRect(0, 0, width, height);
                    const black = context.createLinearGradient(0, 0, 0, height);
                    black.addColorStop(0, "#00000000");
                    black.addColorStop(1, "#ff000000");
                    context.fillStyle = black;
                    context.fillRect(0, 0, width, height);
                    // Paint the corners outside the rounded shape in the popover
                    // color, so the edge blends the final gradient only once.
                    context.fillStyle = root.tokens.raised;
                    context.fillRule = Qt.OddEvenFill;
                    context.beginPath();
                    context.rect(0, 0, width, height);
                    context.roundedRect(0, 0, width, height, radius, radius);
                    context.fill();
                }

                Connections {
                    target: root
                    function onHueChanged(): void {
                        fieldFill.requestPaint();
                    }
                    function onTokensChanged(): void {
                        fieldFill.requestPaint();
                    }
                }
            }

            Rectangle {
                x: root.saturation * field.width - width / 2
                y: (1 - root.brightness) * field.height - height / 2
                width: 16
                height: 16
                radius: 8
                color: Qt.hsva(root.hue, root.saturation, root.brightness, 1)
                border.color: "#ffffff"
                border.width: 2
            }

            UiFocusRing {
                objectName: "focus-ring"
                anchors.fill: fieldFill
                anchors.margins: -4
                tokens: root.tokens
                visible: field.activeFocus && !field.pointerFocus
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                onPressed: mouse => {
                    field.pointerFocus = true;
                    field.forceActiveFocus(Qt.MouseFocusReason);
                    field.pick(mouse.x, mouse.y);
                }
                onPositionChanged: mouse => {
                    if (pressed)
                        field.pick(mouse.x, mouse.y);
                }
            }
        }

        UiSlider {
            id: hueSlider
            objectName: "picker-hue"
            Layout.fillWidth: true
            tokens: root.tokens
            from: 0
            to: 1
            stepSize: 0
            Accessible.name: "Hue"
            onMoved: {
                root.hue = value;
                root.applyHsva();
            }

            background: Rectangle {
                x: hueSlider.leftPadding
                y: (hueSlider.height - height) / 2
                width: hueSlider.availableWidth
                height: 12
                radius: 6
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: "#ff0000"
                    }
                    GradientStop {
                        position: 1 / 6
                        color: "#ffff00"
                    }
                    GradientStop {
                        position: 2 / 6
                        color: "#00ff00"
                    }
                    GradientStop {
                        position: 3 / 6
                        color: "#00ffff"
                    }
                    GradientStop {
                        position: 4 / 6
                        color: "#0000ff"
                    }
                    GradientStop {
                        position: 5 / 6
                        color: "#ff00ff"
                    }
                    GradientStop {
                        position: 1
                        color: "#ff0000"
                    }
                }
            }
        }

        UiSlider {
            id: alphaSlider
            objectName: "picker-alpha"
            Layout.fillWidth: true
            tokens: root.tokens
            from: 0
            to: 1
            stepSize: 0.01
            Accessible.name: "Opacity"
            onMoved: {
                root.alpha = value;
                root.applyHsva();
            }

            background: Item {
                x: alphaSlider.leftPadding
                y: (alphaSlider.height - height) / 2
                width: alphaSlider.availableWidth
                height: 12

                UiColorSwatch {
                    anchors.fill: parent
                    radius: 6
                    color: "transparent"
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop {
                            position: 0
                            color: Qt.hsva(root.hue, root.saturation, root.brightness, 0)
                        }
                        GradientStop {
                            position: 1
                            color: Qt.hsva(root.hue, root.saturation, root.brightness, 1)
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: UiMetrics.gap

            UiColorSwatch {
                Layout.preferredWidth: UiMetrics.buttonVisualHeight
                Layout.preferredHeight: UiMetrics.buttonVisualHeight
                radius: UiMetrics.radius
                color: root.value
            }
            UiField {
                id: hexField
                objectName: "picker-hex"
                Layout.fillWidth: true
                tokens: root.tokens
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: ({
                        "tnum": 1
                    })
                compact: true
                // The popover is raised, so the fields use the hover fill.
                fillColor: root.tokens.hover
                Accessible.name: "Hex color"

                function showValue(): void {
                    text = ColorFormat.format(root.value).toUpperCase();
                    errorText = "";
                }

                Component.onCompleted: showValue()
                onActiveFocusChanged: {
                    if (!activeFocus)
                        showValue();
                }
                onTextEdited: errorText = root.applyText(text) ? "" : "Enter #rgb, #rrggbb or #aarrggbb"
                Keys.onReturnPressed: showValue()
                Keys.onEnterPressed: showValue()

                Connections {
                    target: root
                    function onValueChanged(): void {
                        if (!hexField.activeFocus)
                            hexField.showValue();
                    }
                }
            }
            UiNumberField {
                id: alphaField
                objectName: "picker-alpha-field"
                Layout.preferredWidth: 76
                fillColor: root.tokens.hover
                tokens: root.tokens
                from: 0
                to: 1
                stepSize: 0.01
                displayScale: 100
                suffix: "%"
                messageVisible: false
                Accessible.name: "Opacity percent"
                onValueModified: number => {
                    root.alpha = number;
                    root.applyHsva();
                }
            }
        }

        UiErrorMessage {
            objectName: "picker-error"
            Layout.fillWidth: true
            visible: text !== ""
            tokens: root.tokens
            text: hexField.errorText || alphaField.errorText
        }
    }

    // The sliders write their own value while pressed. Otherwise they follow
    // the picker state.
    Binding {
        target: hueSlider
        property: "value"
        value: root.hue
        when: !hueSlider.pressed
        // An inactive binding leaves the control's own value in place.
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: alphaSlider
        property: "value"
        value: root.alpha
        when: !alphaSlider.pressed
        // An inactive binding leaves the control's own value in place.
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: alphaField
        property: "value"
        value: root.alpha
    }
}
