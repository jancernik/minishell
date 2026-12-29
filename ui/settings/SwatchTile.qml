pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import qs.services
import qs.theme
import qs.ui.components
import "../components/ColorFormat.js" as ColorFormat

// A color setting as a tile: swatch, name and hex. Clicking opens the shared
// picker; a reset button follows the name while the color is modified.
Controls.Button {
    id: root

    required property string path
    required property SettingsColorPicker picker
    property UiTokens tokens: UiPalette
    readonly property var setting: {
        void Config.schemaRevision;
        return Config.settingMap[root.path] ?? null;
    }
    readonly property color value: String(Config.value(root.path, "#000000"))
    readonly property bool modified: Config.hasOverride(root.path)
    readonly property bool active: root.picker.visible && root.picker.path === root.path

    implicitWidth: 180
    implicitHeight: 56
    padding: 10
    enabled: Config.canEdit
    opacity: enabled ? 1 : UiMetrics.disabledOpacity
    text: root.setting?.title ?? root.path
    Accessible.name: root.text + ", " + ColorFormat.format(root.value).toUpperCase()
    onClicked: root.picker.edit(root, root.path, root.text)

    background: UiTonalFill {
        tokens: root.tokens
        radius: UiMetrics.radius
        hovered: root.hovered
        selected: root.active
    }

    UiFocusRing {
        objectName: "focus-ring"
        anchors.fill: parent
        anchors.margins: -4
        tokens: root.tokens
        targetRadius: UiMetrics.radius
        visible: root.visualFocus
    }

    UiPointerCursor {
        objectName: "cursor-handler"
        enabled: root.enabled
    }

    contentItem: Item {
        UiColorSwatch {
            id: swatch
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            height: 30
            radius: UiMetrics.iconRadius
            color: root.value
        }

        Column {
            anchors.left: swatch.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Row {
                width: parent.width
                spacing: 2

                UiText {
                    width: Math.min(implicitWidth, parent.width - (root.modified ? reset.width + 2 : 0))
                    anchors.verticalCenter: parent.verticalCenter
                    tokens: root.tokens
                    variant: "body"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    text: root.text
                }
                UiIconButton {
                    id: reset
                    anchors.verticalCenter: parent.verticalCenter
                    compact: true
                    tokens: root.tokens
                    variant: "quiet"
                    iconName: "undo"
                    accessibleLabel: "Reset " + root.text
                    visible: root.modified
                    onClicked: Config.resetValue(root.path)
                }
            }
            UiText {
                width: parent.width
                tokens: root.tokens
                variant: "value"
                color: root.tokens.muted
                text: ColorFormat.format(root.value).toUpperCase()
            }
        }
    }
}
