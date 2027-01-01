.pragma library

// The optional parts of the shell. `name` is the module's folder, and `settings` its table
// in the settings, whose `enabled` turns it on. `source` is the file that starts it. With
// `beforeWindows` the bar waits for Modules.prepared() at the start, for what has to exist
// before windows do.
const modules = [
    {
        name: "web",
        settings: "web",
        source: "web/WebModule.qml",
        beforeWindows: true
    },
    {
        name: "workspacePreview",
        settings: "workspaces.preview",
        source: "workspacePreview/WorkspacePreviewModule.qml",
        beforeWindows: false
    },
    {
        name: "lock",
        settings: "lock",
        source: "lock/LockModule.qml",
        beforeWindows: false
    }
];
