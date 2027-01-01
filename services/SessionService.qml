pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ControlsLogic.js" as ControlsLogic
import "Lists.js" as Lists

// Keep awake holds a systemd idle inhibitor, which hypridle honors, for as long
// as it is on. The inhibitor ends with the shell, and the next shell of the same
// login takes it up again. Airplane mode soft blocks every radio
// through rfkill and is read back from it.
Singleton {
    id: root

    property bool keepAwake: false
    // A module that brings its own lock screen replaces this.
    property var lockCommand: ControlsLogic.sessionCommands.lock
    // Names the login that Keep awake was turned on in.
    readonly property string login: String(Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "")
    readonly property string runtimeHome: String(Quickshell.env("XDG_RUNTIME_DIR") ?? "")
    // Null until rfkill has answered, or when there are no radios.
    property var airplane: null
    property var watchers: []

    signal settingsRequested

    function setKeepAwake(on: bool): void {
        root.keepAwake = on;
        keepAwakeFile.setText(on ? "on " + root.login + "\n" : "off\n");
    }

    function watch(owner: string, on: bool): void {
        root.watchers = Lists.withOwner(root.watchers, owner, on);
        if (on)
            root.readRadios();
    }

    function readRadios(): void {
        radios.request();
    }

    function setAirplane(on: bool): void {
        root.airplane = on;
        Quickshell.execDetached(["rfkill", on ? "block" : "unblock", "all"]);
        radioCheck.restart();
    }

    function lock(): void {
        Quickshell.execDetached(root.lockCommand);
    }

    function openSettings(): void {
        root.settingsRequested();
    }

    function suspend(): void {
        Quickshell.execDetached(ControlsLogic.sessionCommands.suspend);
    }

    function restart(): void {
        Quickshell.execDetached(ControlsLogic.sessionCommands.restart);
    }

    function powerOff(): void {
        Quickshell.execDetached(ControlsLogic.sessionCommands.powerOff);
    }

    function logOut(): void {
        Quickshell.execDetached(ControlsLogic.sessionCommands.logOut);
    }

    Component.onCompleted: {
        root.keepAwake = keepAwakeFile.text().trim() === "on " + root.login;
        root.readRadios();
    }

    // The runtime directory can outlive a logout, so the file names its login.
    FileView {
        id: keepAwakeFile

        path: root.runtimeHome.startsWith("/") ? root.runtimeHome + "/minishell/keep-awake" : ""
        blockLoading: true
        printErrors: false
    }

    // `cat` ends when its input closes, so the inhibitor also ends with a shell
    // that crashes or is killed.
    Process {
        running: root.keepAwake
        // An inhibitor that ends on its own no longer keeps anything awake.
        onRunningChanged: {
            if (!running && root.keepAwake)
                root.setKeepAwake(false);
        }
        command: ["systemd-inhibit", "--what=idle", "--who=minishell", "--why=Keep awake", "--mode=block", "cat"]
        stdinEnabled: true
    }

    ProbeProcess {
        id: radios
        command: ["rfkill", "-J"]
        stdout: StdioCollector {
            onStreamFinished: root.airplane = ControlsLogic.airplane(text)
        }
    }

    // rfkill applies a change shortly after the command returns.
    Timer {
        id: radioCheck
        interval: 400
        onTriggered: root.readRadios()
    }

    Timer {
        interval: 3000
        repeat: true
        running: root.watchers.length > 0
        onTriggered: root.readRadios()
    }
}
