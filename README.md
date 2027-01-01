# minishell

A small Quickshell shell for Hyprland. It provides:

- a top bar with a centered clock, transparent or joined to the liquid field;
- a per-monitor five-workspace indicator, and an optional preview of the windows on each workspace;
- right side status icons for Bluetooth, network, volume, and battery;
- separate radii for the display, for surfaces, and for the joins between them;
- websites in panels that grow out of any screen edge, each opened with its own key;
- an optional lock screen that takes your password, or your face with howdy;
- persistent, schema-backed settings with live preview;
- a shared color palette and reusable QML controls with a live component gallery;
- a reusable liquid presentation layer rendered as one signed distance field.

Window attention follows the requesting client across workspaces and pulses amber until acknowledged or closed. Requests made on the active workspace are ignored.

## Run

```sh
~/minishell/run.sh
```

Quickshell watches the QML files and reloads the shell while developing.

Rendering defaults are set by pragmas at the top of `shell.qml`, so any launcher gets them: OpenGL with Qt's threaded render loop, and subpixel text antialiasing. A variable already in the environment wins, for example `QSG_RHI_BACKEND=vulkan`. [docs/architecture.md](docs/architecture.md#rendering) explains the choice.

`run.sh --restart` replaces a running instance: it asks it to quit, waits for it, and only signals one that does not respond. A Hyprland binding can restart the shell with it:

```lua
hl.bind("SUPER + SHIFT + R", hl.dsp.exec_cmd("uwsm app -- ~/minishell/run.sh --restart"))
```

With systemd, `run.sh` limits the shell to 6 GB of memory, so a fault in it ends the shell and not the session. The limit does not cover memory of the graphics driver.

Run `run.sh --debug` for a debug build with the debug panel; see [docs/development.md](docs/development.md#debug-tools).

## Settings

Open the dedicated settings window through IPC:

```sh
qs ipc -p ~/minishell call settings toggle
```

The IPC target also exposes `open` and `close`. A Hyprland global-shortcut endpoint named `quickshell:settingsToggle` is registered, so it can be bound with:

```ini
bind = SUPER, COMMA, global, quickshell:settingsToggle
```

### Top bar visibility

The top bar can be hidden temporarily without changing any setting. Hiding it also releases its reserved screen space; the state lives only in memory and resets on reload:

```sh
qs ipc -p ~/minishell call bar toggle
qs ipc -p ~/minishell call bar hide
qs ipc -p ~/minishell call bar unhide
```

Each call prints `true` while the bar is hidden and `false` while it is visible. A Hyprland global-shortcut endpoint named `quickshell:barToggle` is registered, so it can be bound with:

```ini
bind = SUPER SHIFT, B, global, quickshell:barToggle
```

The bar can also peek on the focused monitor while it is hidden or covered by a fullscreen window; while it is in view, a peek does nothing. A peeking bar moves to the `overlay` layer, so it shows above fullscreen windows and over a hidden bar's space without reserving any. It hides again when the pointer leaves it after entering, when the peek is toggled off, or once the bar would be in view anyway:

```sh
qs ipc -p ~/minishell call bar peek
```

The call prints `true` while the bar is peeking. The global-shortcut endpoint is `quickshell:barPeek`:

```ini
bind = SUPER, B, global, quickshell:barPeek
```

The TOML file is the primary configuration interface. Valid edits apply immediately without restarting Quickshell. UI changes preview immediately and are saved after a 250 ms debounce. Each non-default setting has an individual reset control.

Defaults, constraints, descriptions, ordering, and control hints live in [`config/schema.json`](config/schema.json). The schema is internal metadata and the single source of truth for defaults. The complete, documented user configuration is stored outside the repository at:

```text
$XDG_CONFIG_HOME/minishell/config.toml
```

If `XDG_CONFIG_HOME` is unset, the path is `~/.config/minishell/config.toml`. The generated file begins like this:

```toml
version = 1

[palette]
# Single-color liquid surface.
surface = "#000000"
# Workspace attention indicator color.
attention = "#df9540"

[ui]
# Corner radius for inner controls and cards; liquid geometry is separate.
radius = 8

[clock]
# Clock display format.
format = "12-hour"
```

Both the schema and TOML file are watched. Invalid TOML leaves the last valid configuration active. A value that does not fit its setting falls back to that setting's default while the rest of the file applies. Either way the settings window shows the error and takes no edits until the file is fixed. A schema change that conflicts with the current values remains pending until they become compatible. UI saves use atomic replacement and rewrite the complete file in canonical schema order with generated descriptions. Custom comments and formatting remain untouched during text-only editing, but a later UI save replaces them with the canonical form.

The supported TOML surface covers table headers, dotted or quoted keys, booleans, finite numbers, basic and literal strings, and single-line arrays. Duplicate keys, multiline strings, inline tables, and array tables are rejected explicitly because schema-backed settings are scalar. Unknown keys and tables using supported values survive canonical UI rewrites.

### Workspace preview

The preview is off until you turn it on with Settings → Workspaces → Workspace preview, or with `config.toml`, and until then no part of it is loaded. Turning it off restarts the shell.

```toml
[workspaces.preview]
enabled = true
live = false       # keep the windows in the pictures moving
```

Clicking the dot of the workspace on screen shows the monitor's workspaces with a picture of each window. Left and Right move between them, Enter or a number goes to one, and Escape closes the preview. Over a fullscreen window the bar comes into view with it. The pictures are taken when it opens, and again when a window changes size. With `live` they move all the time, which takes some processor time while the preview is open. A window made pseudo-tiled that fits its tile exactly becomes an ordinary tiled one then, because Hyprland does not tell the two apart. Hyprland 0.57.2 can disconnect the shell, which ends it, when a window closes in the instant its picture is asked for. This is rare and needs the preview to be open, mostly with windows that open and close in quick succession. This is [fixed](https://github.com/hyprwm/Hyprland/commit/f60ccba948) after that version. A workspace chosen here grows from its picture to the whole screen, with its windows live and ready for typing from the start, in place of Hyprland's own animation, which the shell turns off for that one switch. The wallpaper in the pictures comes from [awww](https://codeberg.org/LGFae/awww), and without it they have a plain background. The global shortcut `quickshell:workspacesToggle` toggles it on the focused monitor.

With [split-monitor-workspaces](https://github.com/zjeffer/split-monitor-workspaces), the key of the workspace on screen can open it. The binding sends the shell the key's number. While the preview is open the shell sets `MinishellTakesWorkspaceKeys` to get every workspace key, so the picture grows, and a key nobody answers switches as usual. The last of several such keys wins. With a special workspace open, the key only closes that. The binding does not use the global shortcut, because Hyprland then runs its function again when the key is released:

```lua
local newest = 0
local function go_or_show(n)
  local go = smw.workspace(n)
  local tell = hl.dsp.event("minishell-workspace:" .. n)
  return function()
    local taken = MinishellTakesWorkspaceKeys
    if taken then
      newest = newest + 1
      local this = newest
      hl.dispatch(tell)
      hl.timer(function()
        if MinishellTakesWorkspaceKeys == taken and this == newest then
          MinishellTakesWorkspaceKeys = false
          go()
        end
      end, { timeout = 250, type = "oneshot" })
      return
    end
    local special = hl.get_active_special_workspace()
    local before = hl.get_active_workspace()
    go()
    local after = hl.get_active_workspace()
    if not special and before and after and before.id == after.id then
      hl.dispatch(tell)
    end
  end
end

hl.bind("SUPER + 1", go_or_show("1"))
```

### Web panels

A web panel shows a website in a panel that grows out of a screen edge. The page stays loaded while the panel is closed, so it opens at once, keeps its state and can notify. They are off until you turn them on, and until then no part of them is loaded. Settings → Web panels has the switch and adds, changes, renames and removes panels, or `config.toml` does. Turning them off restarts the shell and keeps the panels in the settings.

```toml
[web]
enabled = true

[web.panels.chat]
url = "https://chat.example.com"
edge = "top"       # top, bottom, left or right
width = 60         # percent of the screen
height = 75        # percent of the screen below the bar
preload = true     # load with the shell, or when first opened
profile = ""       # panels with the same profile share logins and a browser
```

The panel is centered along its edge, and `width` or `height` at 100 fills the screen that way. Changes apply at once, and only a new address or profile loads the page again.

Each panel has a global shortcut named after it. A tap opens or closes it on the focused monitor. Held, it shows the panel until the key is let go, and then brings back what was open before.

```lua
hl.bind("SUPER + S", hl.dsp.global("quickshell:web-chat"))
```

IPC does the same from a script. `toggleOn` and `openOn` take a monitor as well, and `list` prints every panel with its state:

```sh
qs ipc -p ~/minishell call web toggle chat
qs ipc -p ~/minishell call web openOn chat DP-1
qs ipc -p ~/minishell call web close
```

One panel is open at a time. Opening another one, an indicator's panel, the notifications or the workspace preview closes it, and so does a click beside it on any monitor. Popups and the volume readout lie on top and leave it open. Escape belongs to the page. Over a fullscreen window the panel comes without the bar, from the screen's edge. When a window turns fullscreen or back while a panel is open, the panel stays and moves with the bar.

A link to another site that asks for a new tab opens in the desktop's browser, and any other link stays in the panel. A window of its own, such as one to log in, shows over the page. A click on a page's notification opens its panel. Menus, file windows and questions of the browser appear inside the panel. A page that goes fullscreen, such as a video, fills the panel.

Web panels need a browser based on Chromium, `chromium` by default, and a small compiled part. The shell builds that itself when the first panel is added and after an update of Qt, in about ten seconds, with `gcc`, `pkg-config`, `wayland-protocols`, `qt6-wayland` and `qt6-declarative`. A panel says so when the browser is missing or the build fails. With `xdg-dbus-proxy` the browser's file window opens inside the panel, and with systemd each browser has a memory limit of its own, `memoryLimit` under `[web]`.

The browsers keep their data in `~/.local/share/minishell-web`, apart from any other browser. Removing a panel leaves its data there. Styles and scripts for a single site go into `~/.config/minishell/web/`, named after the site, such as `chat.example.com.css`. A browser reads them when it starts. They and the links to other sites need an extension, which Google's own builds of Chrome do not load, and in Brave links to other sites open inside the panel, so Chromium is the better choice. Browsers cannot read each other's logins, so changing the browser means logging in again.

### Lock screen

minishell has a lock screen of its own. It is a module and off by default:

```toml
[lock]
enabled = true

[lock.face]
enabled = false
```

The same switches are in Settings, Lock screen. With the module on, the lock button in Controls uses it. This command locks from anywhere else, and returns once every monitor is covered:

```sh
~/minishell/modules/lock/lock.sh
```

Bind a key to it, and let hypridle use it when the computer is idle and before it sleeps:

```lua
hl.bind("SUPER + SHIFT + L", hl.dsp.exec_cmd("~/minishell/modules/lock/lock.sh"))
```

```ini
general {
    lock_cmd = ~/minishell/modules/lock/lock.sh
    before_sleep_cmd = loginctl lock-session
    inhibit_sleep = 3
}
```

`inhibit_sleep = 3` makes hypridle hold the computer awake until the screens are covered. By default it does that only for hyprlock. systemd waits five seconds at most (`InhibitDelayMaxSec` in `logind.conf`) and then sleeps anyway. The command locks while the module is off as well, so that a changed setting never leaves the computer open.

Type the password and press Enter. Escape clears it. The password is checked by the login rules in `/etc/pam.d/system-auth`. If howdy is in those rules itself, it looks for a face with every password, whatever the setting below says.

**Face unlock** looks for your face with [howdy](https://github.com/boltgolt/howdy), which has to be installed and to know your face. The camera starts when you touch the keyboard or the pointer after five quiet seconds, when the computer wakes, or when you press Enter without a password. The password works at the same time, and once you have begun to type it, a face opens the lock only with Enter. After five faces that were not recognized, only the password opens the lock. howdy itself says that it is less secure than a password, and that a good photo might be enough.

If the lock screen crashes, the session stays locked and a new one appears within a second, without the face check. If none comes back, log in on a text console (Ctrl+Alt+F3), and run `hyprctl --instance 0 eval 'hl.clear_crashed_lockscreen()'` there. The log is in `journalctl --user -u 'minishell-lock-*'`.

The lock screen needs systemd.

## Appearance

`[palette]` is the single place to change shell colors. Its default liquid surface is black; it stays a solid field even when inner rows use gradients. `[palette.wash]` has editable rest, hover, and selected start/end colors. `gradientEnabled = false` uses each state's start color as a plain fill. Washes are drawn by `ui/components/UiGradientFill.qml`, a dithered gradient shader, because Qt's own gradients show bands between the few levels a dark wash spans. Changes propagate live through `theme/UiPalette.qml` to the bar, liquid field, and reusable controls in `ui/components/`. The settings editor intentionally retains its fixed neutral colors so an unreadable palette can be repaired. Modal backdrop opacity and geometry remain under `[liquid]`. The single `ui.radius` setting sizes inner control corners, including buttons, fields, list rows, cards, and menus. Icon tiles and larger cards derive their corners from it; it does not change the liquid surface radius. Buttons have a 34 px visual shape within a 44 px target. Keyboard focus draws a shared outer ring that extends 4 px beyond each control; leave at least 6 px clearance and mind clipped containers (see `ui/components/UiFocusRing.qml`).

`palette.iconFontFamily` selects one installed Nerd Font for shell icons without changing the clock or settings text font. Settings lists detected installed families and changes the active font immediately. The UI gallery's **Icons** section shows every icon in the registry, grouped by indicator state, in the active font. Its font picker and previous and next buttons switch the active font live, and a dot marks each icon the font lacks. Different patched typefaces may draw the same codepoint differently, and patch versions may not contain identical glyphs. Built-in drawings cover missing shell icons. Font discovery uses local fontconfig; no font is downloaded.

The bar shows icons alone by default. **Bar → Status** sets `indicators.volumePercentage` for the volume number and `battery.percentage` for the battery number: `low` (the default) shows it only while a discharging battery is at or below `battery.lowThreshold`, `always` keeps it, and `never` hides it. `battery.lowHighlight` tints a low battery with the attention color. With `indicators.percentageOnHover` (on by default), resting the pointer on a volume or battery icon for a moment shows the number in the icon's place, so nothing moves; it stays until the pointer leaves the indicators, then the icon returns a quarter second later. No percentage is revealed while a drawer is open. The indicator slots meet without gaps and the last one reaches the screen's right edge, so the whole strip responds to the pointer. The OSD shows the volume level whenever it changes.

### Indicator drawers

Clicking a bar indicator opens its drawer in the screen's top-right corner, fused with the bar; clicking it again closes it. While a drawer is open, clicking another indicator morphs it to that indicator's view, and scrolling over the indicators or a pane's title steps through the panes in the bar's order: one step per spin of the wheel or touchpad swipe, and another once scrolling has paused for 150 ms. Escape closes it, and so does leaving both the drawer and the bar for 0.4 s once the pointer has been over either, so a drawer opened from the keyboard stays until Escape. A drawer that shrinks away from under a resting pointer stays until the pointer moves. A drawer opened by a touchscreen tap ignores hover: the chrome takes input across the screen, and a tap outside the drawer and the bar closes it without reaching the window below. `qs ipc -p ~/minishell call indicators open bluetooth DP-1` opens a pane on a monitor (empty for the focused one); `toggle <pane> <monitor>` and `close <monitor>` work the same way, and an empty pane toggles the drawer on the last pane shown, Controls before any has been. Opened this way, the drawer takes keyboard focus, exclusively for 100 ms and then on demand, and until the pointer is over the drawer or the bar, the chrome takes input across the screen, as after a touch, so focus stays wherever the pointer is and a click outside closes the drawer. The same holds while a text field in the drawer has the keyboard, so a password never ends up in another window. After that the drawer stays for the answer until the pointer has been over it or a click lands outside. Left and Right step through the panes in the bar's order when the focused control does not use them, Ctrl+Tab and Ctrl+Shift+Tab always do, Tab moves into the pane, and Escape closes it. The global-shortcut endpoints `quickshell:indicatorsToggle` (last pane, Controls at first), `quickshell:bluetoothToggle`, `quickshell:networkToggle`, `quickshell:soundToggle`, `quickshell:batteryToggle` and `quickshell:controlsToggle` act on the focused monitor:

```ini
bind = SUPER, M, global, quickshell:indicatorsToggle
```

`ui/drawers/IndicatorDrawers.qml` is one `LiquidDrawerGroup` (`shell-indicators`) with a pane per view, `IndicatorDrawerLogic.js` decides what a click or a scroll does, and each `BarIcon` names its pane with `paneId`. Indicators without a pane are not clickable.

**Sound** (volume and microphone indicators) has two views. Devices shows the output and input levels with mute buttons and lists the devices to switch to. Apps lists each application that is playing, with its own volume and mute; an application's several streams share one row. Playback streams are found by their node flags, since PipeWire fills in a node's properties, including the application name, only once it is tracked. While Sound is up, the drawer withholds the audio OSD readouts (volume, microphone, output and input changes) through `OsdService.withhold`; any pane can list the OSD keys it shows in `osdKeys`. `AudioService` exposes `outputs`, `inputs`, `streams`, `setVolume`, `setStreamVolume`, and `toggleStreamMute` for it. Volume writes pass through `WriteThrottle`, which keeps at most one pending write per device or application per frame, so a dragged slider never builds a backlog. After a drag, `UiLevelRow` keeps the dragged value until the device reports it back. Setting a level unmutes, as with the volume keys. A Bluetooth headset microphone reaches apps through a loopback source whose level lives elsewhere: on the hardware input while the mic is active, and on the headset's input route while it is idle. Quickshell reaches neither, so its volume and mute go through `wpctl`, to the hardware input or else the loopback, at most every 50 ms. Like pavucontrol, the panel can set an idle headset mic's level, which applies when it becomes active.

**Bluetooth** lists the default adapter's devices under Connected, My devices and Nearby, with the adapter switch in the header. A device keeps one row, which glides to its new section when it connects, disconnects or pairs. A connected row shows the device's battery when it reports one and opens to Disconnect and Forget. A known device connects on click; its chevron opens Connect and Forget. Forget asks for a second click. Nearby lists devices with a real name; its search button starts discovery, which stops when the pane is left. Pairing a nearby device trusts and connects it once paired; a code to confirm is shown by the system pairing agent, such as blueman-applet, since Quickshell has none. While Bluetooth is off, the known devices stay listed, dimmed. A blocked radio is unblocked with `rfkill` when switched on. Attempts that fail show "Couldn't connect" or "Couldn't pair" for a few seconds. `BluetoothService` holds this state and `BluetoothLogic.js` the grouping and labels.

**Network** has the Wi-Fi switch in its header, the joined network under Connected, saved networks in range under Available, wired and Tailscale under a Wired or VPN section, then Other networks and Saved networks; without a Wi-Fi adapter the header reads Wired. Other networks is collapsed when the drawer opens; opening it, or its search button, asks NetworkManager for a rescan (`nmcli device wifi list --rescan yes`), and the title reads Searching until the results are in. Scanning stops when the pane is left. Saved networks, also collapsed, lists every saved Wi-Fi profile, in range first; one in range joins on click, one out of range reads Not in range, and each chevron opens Forget, which deletes the profile with `nmcli`. Networks are ranked strongest first while a scan brings them in, then hold their order, and later ones join at the end. A saved or open network joins on click; a saved one's chevron opens Connect and Forget. A secured new network opens a password field in place; a wrong password shows on the field until it is edited, and the profile NetworkManager saved for the failed join is removed. Cancel stops a join, removes the profile a first join saved, and returns to the network joined before. Hidden network… joins by name through `nmcli`. Ethernet is shown while a cable is in, with its speed. Addresses show only in open rows. Tailscale is shown when installed, with its address to copy; turning it on or off needs root unless your user is its operator, so the drawer does not. Addresses refresh only while the drawer is up. `NetworkService` holds this state and `NetworkLogic.js` the ranking and labels.

**Battery** opens from the battery indicator, which shows only on machines with a battery. It has the level with the time left or to full, the last 24 hours as a graph with the spans plugged in shaded, the power mode (Saver, Balanced and, where the hardware has it, Performance) through power-profiles-daemon, and the last full charge and health. The history comes from UPower's `GetHistory`, read while the drawer is up; samples UPower marks unknown, such as while the machine was off, are left out, so the line runs straight across such gaps. Changing the power mode needs the polkit rule power-profiles-daemon ships for active sessions. `BatteryService` holds this state and `BatteryLogic.js` the history and labels.

**Controls** opens from the cog at the end of the status icons. It has one brightness level for every display; with several displays, the chevron beside Displays opens a level for each one, named Left, Center and Right by their place (Built-in for a laptop panel). A level set from the drawer shows at once and stays until the daemon reports it back or writes have been quiet for 3 s, so the other sliders follow a dragged one without waiting for slow DDC writes. On a machine with a keyboard backlight, the same card picks its step (Off, Low, Medium, High for a three-step LED; a level for a finer one). Then Keep awake, which holds a systemd idle inhibitor that hypridle honors until it is turned off or you log out, also across a restart of the shell, and which turns itself off if the inhibitor ends; Airplane mode, which soft blocks every radio with `rfkill` and reads the state back; and settings, lock (`loginctl lock-session`) and power. While Controls is up it withholds the brightness and keyboard OSD readouts. `KeyboardBacklightService` sets the keyboard backlight through UPower's `KbdBacklight` object with `gdbus`, which needs no root, and polls its sysfs LED every 200 ms, since hardware keys change the LED without telling UPower or raising a file event. A change not requested by the shell shows the keyboard OSD. `BrightnessService.set` queues a level and replaces any level still queued for the same displays, so a dragged slider never builds a backlog; its `devices` list changes only when displays come or go, and levels live in `levels`. `SessionService` holds the toggles and actions and `ControlsLogic.js` the display names and levels.

**Power** is a modal drawer at the bottom center of the monitor, over the modal backdrop, with Suspend, Log out, Restart and Shut down; all but Suspend ask for a second click. The Controls power button opens it on its own monitor, and the global shortcut `quickshell:powerToggle` toggles it on the focused one (`bind = SUPER SHIFT, M, global, quickshell:powerToggle`); `qs ipc -p ~/minishell call liquid openPresentationOn power DP-1` opens it on a named monitor. It lives in `windows/PowerWindow.qml`.

### Notifications

minishell is the session's notification server (`org.freedesktop.Notifications`, Desktop Notifications 1.3 less the activation token). No other daemon may run alongside it: one that holds the name, or that D-Bus activates while the shell restarts, keeps the shell from it until that daemon exits. To use another daemon such as swaync, dunst or mako, turn off Settings / Notifications / Show notifications (`notifications.enabled = false`): the server then never starts and the clock opens nothing. A running server keeps the bus name until its process exits, so turning the setting off restarts the shell through `run.sh`; turning it on starts the server at once. It supports body markup (`b`, `i`, `u`, links and local images; everything else is shown as text; blank lines are dropped), the `x-kde-origin-name` hint, which keeps a browser's site name out of the body and shows it beside the app name (a body that opens with a line holding only a link to the site, as from a browser started before the shell, is read the same way), images and app icons, actions and action icons, inline reply, urgency, `resident`, `transient`, replacement in place, the common `value` hint as a progress bar, and the `sound-name`, `sound-file` and `suppress-sound` hints through `canberra-gtk-play`. A notification that names no sound plays the one set under Settings / Notifications / Sound (a freedesktop theme sound, a file, or none), with a separate choice for critical ones.

New notifications pop up at the top center of the focused monitor, under the clock, newest first and at most Settings / Notifications / Popups at once. A popup stays for the time its app asks, or the configured time when the app leaves it to the server; critical ones stay until dismissed, and the pointer over the popups pauses them. While a fullscreen window covers the monitor, popups are held, except critical ones, which show over it on a surface of their own, without the bar. Critical popups are pushed out only by newer critical ones. While a reply is typed, its popup stays, and Escape or a click elsewhere returns the keyboard to the window below; the text is kept with the notification, in the popup and in the center. Leaving the popups keeps a notification in the center until it is dismissed, acted on or closed by its app; transient ones expire instead. Clicking a card runs the app's default action, or focuses its most recent window, since the server sends no activation token.

A bell beside the clock, right of the time so the time stays centered, shows while notifications have arrived since the center was last opened (Settings / Notifications / Unseen indicator); clicking it opens the center too. The clock opens the center: every notification grouped by app, newest group first, groups of three or more collapsed behind their newest card. Opening it retires the popups, and notifications that arrive while it is open show only there. Its order holds while it is open, and new notifications join at the top once the pointer is off the list, so a click never lands on something that just moved; critical ones join at once. With nothing in it, it reads No notifications. It closes like the indicator drawers, and from the clock. The center survives restarts in `$XDG_STATE_HOME/minishell/notifications.json`, without actions and without transient notifications or images held only in memory; across a QML reload the notifications stay live.

```sh
qs ipc -p ~/minishell call notifications toggle ''   # the center on the focused monitor
qs ipc -p ~/minishell call notifications list
qs ipc -p ~/minishell call notifications invoke 12 default
qs ipc -p ~/minishell call notifications reply 14 'On my way'
qs ipc -p ~/minishell call notifications dismiss 12
qs ipc -p ~/minishell call notifications clear
```

IDs are the ones `Notify` returned. The global shortcut `quickshell:notificationsToggle` toggles the center on the focused monitor:

```ini
bind = SUPER, N, global, quickshell:notificationsToggle
bind = SUPER SHIFT, N, global, quickshell:notificationsClear
```

`quickshell:notificationsClear` clears every notification, like Clear all, and both close the center, as does dismissing its last notification. The center and the indicator drawer close each other, so only one is open at a time.

`NotificationService` holds the server and history, `NotificationLogic.js` the markup, timing, grouping and history format, `ui/drawers/NotificationDrawer.qml` the drawer, and `ui/drawers/NotificationAlerts.qml` the critical popups over a fullscreen window.

### Optional brightness control

`~/.scripts/brightness/brightness.sh` is an optional CLI and daemon (a dictate-style `~/.scripts/brightness/` directory: bash wrapper plus Python implementation, no venv needed since it is stdlib-only). It requires Python 3 and either `brightnessctl` with a backlight device or `ddcutil` with DDC-capable displays. Minishell never starts it automatically. If it is absent or not running, `BrightnessService` is inactive and the shell works normally without brightness controls or brightness OSD events. Debug previews remain synthetic.

Start the daemon once from Hyprland's startup configuration: `~/.scripts/brightness/brightness.sh daemon`. The `daemon` command runs the supervisor; it restarts a dead worker process. Discovery runs once when the daemon starts. It does not poll DDC or retry failed writes in the background; after a monitor change or discovery failure, run `refresh` explicitly. The single-instance lock prevents duplicate writers. Existing brightness key bindings keep working. Stop the previous daemon before starting the new one. Laptop backlight authorization may depend on the active graphical login; a daemon started over SSH can accept commands without permission to change the backlight. Check the `error` field from `list` or `brightness.log` if the OSD changes but the display does not. `brightness.log` (rotated) and `brightness-saved.json` live in `$XDG_STATE_HOME/minishell/` (or `~/.local/state/minishell/` when unset). The socket, lock, and atomic `brightness.json` status file live in `$XDG_RUNTIME_DIR/minishell/`.

```sh
~/.scripts/brightness/brightness.sh list                 # JSON inventory with backends, values, connectors and errors
~/.scripts/brightness/brightness.sh refresh              # request one discovery after changing monitors
~/.scripts/brightness/brightness.sh +5                   # all connected devices, in parallel
~/.scripts/brightness/brightness.sh -m DP-2 65           # one display, by DRM connector
~/.scripts/brightness/brightness.sh -m eDP-1 -5          # internal laptop display
~/.scripts/brightness/brightness.sh save                 # save levels by stable display identity
~/.scripts/brightness/brightness.sh dim                  # dim silently (save separately first)
~/.scripts/brightness/brightness.sh restore              # restore only the saved devices still connected
```

DDC detection uses the reported DRM connector, not detection order or bus number. A display without an unambiguous connector can be targeted only by its ID from `list`, such as `ddc:i2c-4`; it is never guessed to be `DP-1`. Backlight changes coalesce for 10 ms and DDC changes for 100 ms. Separate workers keep slow DDC writes from blocking the built-in backlight. The daemon serializes writes per device, applies all-device writes concurrently, and times out slow tools. Each requested DDC write gets at most one immediate retry; there is no periodic hardware polling. `refresh` requests a one-time asynchronous discovery; `list` shows the resulting devices. DDC saved levels are keyed by unique reported monitor serial, so they follow a display when its connector changes. Displays without a unique serial are omitted from restore to avoid writing a saved level to the wrong physical monitor. Laptop backlights are saved by their sysfs identity. `qs ipc -p ~/minishell call brightness available` reports whether the shell sees the running service; `call brightness adjust +5 all` and `call brightness adjust 65 DP-2` use the QML client. Existing Hyprland bindings may keep calling the CLI. Both paths produce OSD readouts on the affected monitor (all-display changes show on the focused monitor); dim and restore are silent.

### PipeWire audio

`AudioService` is an optional client. It probes with `pw-cli` and loads the native PipeWire backend only after the server answers. It observes actual default output/input devices, volume, and mute state; existing external `wpctl` key bindings do not need to change. Output and microphone level changes use the compact level OSD. Confirmed default output and input changes show device messages in separate scroll groups, except for a change made with the switcher, which has shown it already. The first device observed after startup is silent. A newly selected device's volume and mute state seed a silent baseline after its PipeWire node is ready and a short settle; later changes show level OSD. If PipeWire is unavailable, default nodes are missing, or an action cannot be applied, the affected controls return `false` and no OSD is shown. There is no PulseAudio or command-line fallback.

The optional IPC client can list devices or request changes without editing Hyprland bindings:

```sh
qs ipc -p ~/minishell call audio available
qs ipc -p ~/minishell call audio outputs
qs ipc -p ~/minishell call audio inputs
qs ipc -p ~/minishell call audio cycleOutput
qs ipc -p ~/minishell call audio cycleInput
qs ipc -p ~/minishell call audio setOutput 'node.name from outputs'
qs ipc -p ~/minishell call audio setInput 'node.name from inputs'
qs ipc -p ~/minishell call audio adjustOutput 5
qs ipc -p ~/minishell call audio toggleInputMute
```

`setOutput` and `setInput` submit a preference. The OSD reports only a confirmed default change. Changes from other PipeWire clients are observed too. Volume adjustments are clamped to 0–100%, and the list commands return `[]` when PipeWire is unavailable.

A volume key pressed at 0 or 100% changes nothing, so PipeWire reports nothing to show. A second binding on the same keys shows the level then, and does nothing in between:

```lua
hl.bind("XF86AudioRaiseVolume", hl.dsp.global("quickshell:volumeLimit"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.global("quickshell:volumeLimit"), { locked = true, repeating = true })
```

One key can step through the devices while its modifier is held, and switch when it is let go. The switcher at the bottom edge opens with the mark on the device in use, moves it to the next one, and closes when the key is let go. A short press closes it as soon as the move has been seen. The binding sends the shell the direction and a number that counts the presses. The shell answers by setting `MinishellSoundKey` to that number, and a press without an answer runs `~/.scripts/audio-cycle.sh`, so the key works without the shell too:

```lua
MinishellSoundKey = 0
local presses, held = 0, false
local function sound_step(kind)
  return function()
    presses, held = presses + 1, true
    local this = presses
    hl.dispatch(hl.dsp.event("minishell-sound:" .. kind .. ":" .. this))
    hl.timer(function()
      if MinishellSoundKey < this then hl.exec_cmd("~/.scripts/audio-cycle.sh " .. kind) end
    end, { timeout = 250, type = "oneshot" })
  end
end
hl.bind("SUPER + Tab", sound_step("output"))
hl.bind("SUPER + SHIFT + Tab", sound_step("input"))
for _, key in ipairs({ "SUPER + Super_L", "SUPER + SHIFT + Super_L" }) do
  hl.bind(key, function()
    if not held then return end
    held = false
    hl.dispatch(hl.dsp.event("minishell-sound:done"))
  end, { release = true, transparent = true, non_consuming = true })
end
```

`audio-cycle.sh` can also be bound directly, and then switches with each press. It is PipeWire-only (requires `pw-dump`, `jq`, and `wpctl`), reads JSON to sort devices by node name, and silently does nothing with zero or one device or no server. The shell observes the confirmed switch and shows the OSD on its own:

```lua
-- your binds file; keys are examples
hl.bind("SUPER, F9", hl.dsp.exec_cmd("~/.scripts/audio-cycle.sh output"), {})
hl.bind("SUPER, F10", hl.dsp.exec_cmd("~/.scripts/audio-cycle.sh input"), {})
```

`audio-cycle.sh output list` (or `input list`) prints `id<TAB>node.name` lines without changing state.

### Reusable OSD

`OsdService` routes transient readouts to the focused monitor by default, or to an explicit monitor name. A view that already shows some readouts calls `OsdService.withhold(owner, keys)` while it is up and `withhold(owner, [])` when it goes; requests with a withheld key are accepted and not shown, and a withheld readout already on screen is withdrawn, which brings back a held message waiting behind it. Call `showLevel({key, label, iconName, value, valueText?, holdMs?}, monitorName?)` for a passive 0–100 level or `showMessage({key, text, iconName, holdMs?, cycleGroup?, scrollDirection?}, monitorName?)` for a single-line event. For example:

```qml
OsdService.showLevel({ key: "volume", label: "Volume", iconName: "volume", value: 62 })
OsdService.showMessage({ key: "audio-output", cycleGroup: "audio-output",
    iconName: "speaker", text: "Built-in speakers" })
```

The caller owns the actual device state. Valid requests return `true`; invalid values or unknown monitors return `false` without replacing the current OSD. Level values are clamped, omitted value text becomes a rounded number without a percent sign, and unsupported icons use the device glyph. The number occupies a fixed-width slot with tabular digits, so the progress bar does not shift. Audio requests include `audioSource`, `muted`, and `storedValue` (the underlying numeric level); muting empties the bar while the numeric level stays visible. The bar and OSD share the level-sensitive audio icon. The brightness sun scales smoothly with the level at a constant color and opacity without shifting the row. The latest request on each monitor wins. Level readouts show an icon, thin bar, and value on one line. Updates to the same level stay in place; ordinary changes crossfade without moving their content while the bottom-centered liquid frame morphs. Confirmed output and input changes show only the device name; their icons retain the device kind. When a visible message changes within the same nonempty `cycleGroup` and keeps its icon, only its text scrolls while the icon stays still within the resizing frame. Set **Motion → Message scroll** in Settings, or set `scrollDirection = "top-to-bottom"` under `[osd]` in `config.toml`, to change the default from bottom-to-top. A message can override the preference with `scrollDirection: "top-to-bottom"` or `"bottom-to-top"`. The direction is chosen when the message arrives, so changing the setting does not reverse an in-progress scroll. Different groups, including output to input, crossfade. Identical messages only restart auto-dismiss. The debug panel's Output and Input buttons cycle through local sample names to exercise both transitions. Default hold times are 1.8 seconds for levels and 3 seconds for messages; `holdMs` can override them within 0.5–10 seconds. `OsdService.hide(monitorName?)` closes it early. The OSD is click-through and never takes keyboard focus. Optional brightness events come from `BrightnessService`; PipeWire audio events come from `AudioService`.

Scripts can submit the same passive OSD requests through the production `osd` IPC target. No audio or brightness backend is needed. Quote script output as one argument:

```sh
qs ipc -p ~/minishell call osd message 'Backup complete'
qs ipc -p ~/minishell call osd messageIcon 'Backup complete' check
qs ipc -p ~/minishell call osd messageOn 'VPN connected' wired DP-2
result="$(my-script)"
qs ipc -p ~/minishell call osd message "$result"
```

`message` (or its `text` alias) shows text alone on the focused monitor. `messageIcon` adds an icon; `messageOn` selects a monitor and accepts `""` as its icon argument for text alone. Quickshell IPC requires a fixed number of arguments, so each form has its own function. Icon names come from [`ui/components/IconGlyphs.js`](ui/components/IconGlyphs.js), for example `check`, `bell`, `error`, `wifi`, `refresh`, and `device`. Unknown *supplied* icons fall back to `device`; omitted icons leave no glyph or empty space. Empty text or an unknown monitor returns `false` without changing the OSD.

For a stable script identity, duration, or text-scroll group, send one JSON argument to `osd request`. Generate dynamic JSON with `jq` so quotes and newlines in script output remain safe:

```sh
result="$(my-script)"
payload="$(jq -nc --arg text "$result" '{key:"backup", text:$text, icon:"check", holdMs:4000}')"
qs ipc -p ~/minishell call osd request "$payload"

qs ipc -p ~/minishell call osd request \
  '{"kind":"level","key":"upload","label":"Upload","value":72,"icon":"refresh","holdMs":2500}'
```

The default `kind` is `message`. Message fields are `text` (required), `key`, optional `icon`, `monitor`, `holdMs`, `group`, and `scrollDirection`. A nonempty `group` scrolls text between *visible* messages with the same group and icon; otherwise requests crossfade. `scrollDirection` accepts `top-to-bottom` or `bottom-to-top` and defaults to the OSD setting. For `kind: "level"`, supply `label` and a numeric `value` in the 0–100 range; `valueText` optionally replaces the displayed number. Omitting `icon` from a level gives the progress bar more horizontal space. `key` identifies updates from one script, and defaults to `default`. Script keys and groups are prefixed internally so they cannot collide with audio or brightness readouts. All requests share the per-monitor OSD: the latest request wins and restarts its timer. The default holds are 3 seconds for messages and 1.8 seconds for levels; `holdMs` accepts 500–10000 milliseconds. Script message whitespace is collapsed and text over 512 characters is shortened with an ellipsis, then elided to fit the monitor. The IPC prints `true` or `false`; check that value if your script needs to know whether minishell accepted the request.

To keep a script readout visible until a job finishes, set `hold: true` in a JSON request. It stays on screen indefinitely until `unlock` or `dismiss`, even if `holdMs` is set. `unlock` starts its normal `holdMs` countdown from that point; `dismiss` removes the held readout immediately. The key is the unprefixed `key` from the request. Use `unlockOn` or `dismissOn` with a monitor name for a targeted request:

```sh
qs ipc -p ~/minishell call osd request \
  '{"key":"backup","text":"Backing up…","icon":"refresh","hold":true,"holdMs":4000}'
# Run the job; send another request with hold:true and the same key to update the readout.
qs ipc -p ~/minishell call osd request \
  '{"key":"backup","text":"Backup complete","icon":"check","hold":true,"holdMs":4000}'
qs ipc -p ~/minishell call osd unlock backup
# Or discard it immediately: qs ipc -p ~/minishell call osd dismiss backup
# For DP-2: qs ipc -p ~/minishell call osd unlockOn backup DP-2
```

There is one held request per monitor; a new held request replaces the old one. Ordinary script, volume, brightness, and device events temporarily replace it, then the held readout returns when the event's own timeout ends. If unlocked during an interruption, its countdown begins on return; if interrupted after unlocking, the remaining time pauses until it returns. An unknown key or monitor returns `false` without affecting the visible event. The held overlay remains mapped while visible, so use `unlock` or `dismiss` when the job ends.

The debug panel's OSD buttons and the debug IPC target offer synthetic previews without changing system state:

```sh
qs ipc -p ~/minishell call debug previewLevel volume 62 DP-1
qs ipc -p ~/minishell call debug previewLevel brightness 72 DP-1
qs ipc -p ~/minishell call debug previewDevice output 'Built-in speakers' DP-1
qs ipc -p ~/minishell call debug previewDevice output 'USB headset' DP-1
qs ipc -p ~/minishell call debug previewDevice input 'USB microphone' DP-1
```

### Status files

A script that runs for a while, such as dictation, can keep its readout in a file instead of sending IPC requests. The shell watches `$XDG_RUNTIME_DIR/minishell/osd/`, which it creates with mode 0700, and shows each `<key>.json` there as a held readout. Replace the file atomically, by writing a temporary file in the same directory and renaming it over the old one:

```json
{"version": 1, "pid": 4242, "pidStart": 567890, "held": true, "text": "Recording…", "icon": "mic", "monitor": "DP-1", "holdMs": 3000, "updatedAt": 1732212345678}
```

- A held readout (`"held": true`) stays while process `pid` lives. `pidStart`, field 22 of `/proc/<pid>/stat`, keeps a reused PID from passing as the owner; leave it out to check the PID alone. When the owner exits, crashes or is killed, the readout goes within a second.
- The last readout of a job sets `"held": false`. It shows for `holdMs` from `updatedAt`, so one found after a restart has already expired.
- Removing the file lets a held readout count down its `holdMs`.
- `text`, `icon` and `monitor` follow the `osd request` rules. A readout for a monitor that is gone shows on the focused one.

Unlike IPC requests, status files survive shell reloads and restarts: the readout comes back from the file. The shell writes its process ID to `.reader` in the same directory, so a script can tell whether a running shell reads the files and fall back to IPC when none does.

## Target environment

- Quickshell 0.3.2
- Qt 6.12
- Hyprland 0.57.2 with Lua configuration enabled
- Chromium 159, only for web panels

## Documentation

- [docs/style-guide.md](docs/style-guide.md): the intended look, motion and interaction, and how to extend them.
- [docs/architecture.md](docs/architecture.md): windows, rendering and the liquid presentation layer.
- [docs/development.md](docs/development.md): checks, tests, measurement and debug tools.
- [docs/performance.md](docs/performance.md): reference measurements.
