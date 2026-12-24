import QtQuick
import qs.services
import qs.ui.components

// The settings window's shared color picker. Each edit is written to the
// setting it was opened for.
UiColorPicker {
    id: root

    property string path: ""

    // Opens the picker for `settingPath` below `anchor`, or closes it when it
    // is already open there.
    function edit(anchor: Item, settingPath: string, heading: string): void {
        root.path = settingPath;
        root.toggleFor(anchor, Config.value(settingPath, "#000000"), heading);
    }

    onEdited: value => Config.setValue(root.path, value)
}
