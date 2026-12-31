pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.services
import "ModuleList.js" as ModuleList
import "../services/ConfigLogic.js" as ConfigLogic
import "../services/Toml.js" as Toml

// Which optional modules run, and what they tell the shell's windows. ShellModules loads
// them.
Singleton {
    id: root

    // The names of the modules that are on in the settings file. The settings themselves
    // are read too late for the first frame.
    readonly property var enabledAtStart: {
        try {
            const document = Toml.parse(startFile.text());
            const on = module => ConfigLogic.lookup(document, module.settings + ".enabled").value === true;
            return ModuleList.modules.filter(on).map(module => module.name);
        } catch (error) {
            return [];
        }
    }
    // The modules that windows still wait for.
    property var _awaited: {
        const early = ModuleList.modules.filter(module => module.beforeWindows).map(module => module.name);
        return root.enabledAtStart.filter(name => early.includes(name));
    }
    readonly property bool preparing: root._awaited.length > 0

    // Windows that exist lack what a module has made since, and have to be mapped again.
    signal windowsOutdated

    // The module called `name` has made what windows need, or needs nothing.
    function prepared(name: string, madeSomething: bool): void {
        const waiting = root.preparing;
        root._awaited = root._awaited.filter(awaited => awaited !== name);
        if (madeSomething && !waiting)
            root.windowsOutdated();
    }

    FileView {
        id: startFile

        path: Config.userConfigPath
        blockLoading: true
        printErrors: false
    }

    // The bar never waits longer than this.
    Timer {
        interval: 1000
        running: root.preparing
        onTriggered: root._awaited = []
    }
}
