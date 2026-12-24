import QtQuick
import Quickshell
import qs.theme
import qs.ui.settings

FloatingWindow {
    id: root

    visible: false
    implicitWidth: 880
    implicitHeight: 680
    minimumSize: Qt.size(720, 480)
    title: "Minishell Settings"
    color: SettingsPalette.surface

    function reveal(): void {
        root.visible = true;
    }

    function dismiss(): void {
        root.visible = false;
    }

    function toggle(): void {
        if (root.visible)
            root.dismiss();
        else
            root.reveal();
    }

    onClosed: root.visible = false

    // Escape first closes the color picker or clears the search.
    Shortcut {
        sequences: [StandardKey.Cancel]
        enabled: root.visible
        onActivated: {
            if (!view.dismiss())
                root.dismiss();
        }
    }

    SettingsView {
        id: view
        anchors.fill: parent
    }
}
