.pragma library

// The optional parts of the shell. `name` is the module's table in the settings, whose
// `enabled` turns it on, and `source` the file that starts it. With `beforeWindows` the
// bar waits for Modules.prepared() at the start, for what has to exist before windows do.
const modules = [
    {
        name: "web",
        source: "web/WebModule.qml",
        beforeWindows: true
    }
];
