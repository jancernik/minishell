# minishell architecture

How the shell is put together: the windows it maps, how they render, and the liquid presentation layer drawn into them. The user guide is the [README](../README.md); checks, tests and tools are in [development.md](development.md).

## Windows and layers

Every visible part of the shell is a Wayland surface of its own, created through the layer-shell protocol. Hyprland stacks layer surfaces in four layers around ordinary windows: `background`, `bottom`, then the application windows, then `top` and `overlay`. Each Quickshell `PanelWindow` is one such surface, and each is also a separate Qt Quick window with its own render thread and graphics resources. On each monitor the shell maps:

| surface | layer | size | mapped |
| --- | --- | --- | --- |
| bar strut (`minishell-bar-strut`) | bottom | full width, 1 px | always; reserves the bar's height |
| chrome (`minishell-chrome`) | top, or overlay while the bar peeks | full screen | always; bar, drawers, notifications |
| two corner strips (`minishell-screen-corner`) | overlay | full width, 64 px, top and bottom | always; a corner mask at each end |
| OSD (`minishell-osd`) | overlay | full screen | while a readout shows |
| critical notifications (`minishell-notifications`) | overlay | full screen | while one shows over a fullscreen window |
| modal host (`minishell-modal`) | overlay | full screen | while a modal is open |
| outside of web panels (`minishell-web-outside`) | overlay | full screen below the bar | while the web module has panels; takes a click only while one is open on another monitor |

The settings window is an ordinary window. A hidden surface releases its graphics device, so the OSD, critical notification and modal hosts cost nothing while idle. Every mapped surface costs a render thread and graphics resources whatever its size, so the two corners of an edge share one strip, transparent and click-through between them.

The corner masks sit on the overlay layer so that the display looks rounded even over fullscreen games. Hyprland can hand a fullscreen game's frames straight to the display ("direct scanout") and let it tear for lower latency only when nothing is drawn above it, so any overlay surface, the corners included, rules both out on that monitor. Hyprland reports the reason in `hyprctl monitors -j` (`directScanoutBlockedBy`, `tearingBlockedBy`). While both are off in Hyprland's configuration, the corners cost nothing extra; with them on, the trade is a compositing pass per frame, well under a millisecond on a desktop GPU, against rounded corners over games.

### Layer details

The chrome surface covers the whole screen on the layer-shell `top` layer, reserves no space, and has an input region covering only its shapes, so every pointer event that misses a surface passes through. Fullscreen windows may cover it, except while the bar peeks or a web panel is open; the surface then moves to the `overlay` layer. It does so for every web panel, so a window that turns fullscreen under one leaves it in view, and the panel hangs from the bar's moving edge (`LiquidContainer.carried`) without changing the page's size. Quickshell sends a layer change with the next frame, and a covered surface may never get one, so a peek over a fullscreen window maps the surface anew. Hyprland also keeps showing a surface that came down from the `overlay` layer over a fullscreen window, so the bar then stays out of view on its own until that window is gone. The passive OSD has its own `overlay` layer surface with an empty input region, so it remains visible over fullscreen windows without bringing the bar along. It is unmapped when idle; the chrome surface yields one shape slot while it is shown to keep the per-monitor budget at eight.

The bar's height is reserved by a separate one-pixel strut on the `bottom` layer. Its surface size never changes, so adjusting the bar height moves the reservation without resizing a layer surface. The painted bar is rounded to whole display pixels, so its edge stays sharp at fractional scales.

The corner strips use the `overlay` layer, reserve no space, and have empty input regions. Hyprland therefore keeps them above ordinary fullscreen windows while pointer input passes through them. They can appear later than the bar, so the chrome surface paints the two top corners as well.

Each surface sets a stable namespace for window rules: `minishell-chrome` for the chrome surface, `minishell-osd` for the passive overlay, `minishell-notifications` for critical notifications over a fullscreen window, `minishell-modal` for the modal overlay, `minishell-bar-strut` for the strut, and `minishell-screen-corner` for the corner strips. The shell blurs the modal backdrop itself, so a Hyprland layer blur rule on `minishell-modal` is not needed; its blur cannot fade out. The modal overlays are unmapped when idle, unless `backdropBlur` is on with the Vulkan backend.

## Rendering

Qt Quick draws through a graphics backend (Qt's RHI): OpenGL or Vulkan on Linux. Two properties of NVIDIA's driver decide the choice.

- With OpenGL, Qt finds no threaded OpenGL support on NVIDIA and falls back to its basic render loop, which advances animations on a 16 ms timer: about 60fps on a 144 Hz display. `QSG_RENDER_LOOP=threaded` overrides that and gives each window a render thread synced to the display.
- With Vulkan, Qt creates a Vulkan device per window, and each costs about 69 MiB of video memory, 40 MiB of pinned system memory and 90 MiB of resident memory, whatever the window's size. The 21 surfaces this shell keeps mapped on three monitors came to 1.7 GiB of video memory.

Measured on three 2560 × 1440, 144 Hz monitors with an RTX 4070 Ti (details in [performance.md](performance.md)):

| | video memory | resident memory | drawer animation | CPU per drawer open and close |
| --- | --- | --- | --- | --- |
| Vulkan | 1735 MiB | 2106 MiB | 145fps, p95 frame 7.2 ms | 0.31 s |
| OpenGL, threaded loop | 436 MiB | 963 MiB | 145fps, p95 frame 7.1 ms | 0.31 s |

The shell therefore defaults to OpenGL with the threaded loop. With the idle modal hosts unmapped as well, it settles at about 290 MiB of video memory and 830 MiB resident. Qt enables subpixel text antialiasing by default only on Vulkan, so `QSG_DISTANCEFIELD_ANTIALIASING=subpixel` keeps text identical; screenshots of both backends match pixel for pixel in the bar, the corners and the text. The gradient fills' dither noise mirrors vertically between the backends, a pattern of one-level differences that cannot be seen.

Two workarounds apply only to Vulkan on NVIDIA. Releasing a screen capture imported as a dmabuf can stall a Vulkan shell for over ten seconds, so set `QS_DISABLE_DMABUF=1` with Vulkan; OpenGL keeps dmabufs and their copy-free captures. Unmapping windows that drew the backdrop blur stalls Qt's Vulkan renderer for seconds, so with Vulkan the blurring modal hosts stay mapped while idle; OpenGL unmaps them.

Qt Quick redraws a whole window whenever anything in it changes, and the chrome window covers the screen, so each frame of a drawer animation repaints the monitor's liquid field and Hyprland recomposites it. Between animations nothing redraws: the idle shell uses no GPU time.

## Device switcher

`SoundPicker` keeps the sound device stepped to while a key is held, and `AudioService` hears of it when the key is let go. `OsdDrawer` holds one `DeviceSwitcher` pane per direction of sound beside its snapshot panes. The pane is live, has no input region like the other readouts, and has no timer of its own to close: it leaves once the key is let go and the mark has reached the picked device.

## Modules

A module is an optional part of the shell with a folder of its own in `modules/`. It holds everything of the feature: its QML, scripts and compiled parts. The rest of the shell works without it and never names what is in it. A module is off until the setting `enabled` in its table is true, and while it is off none of its files are compiled and nothing of it is created, built or run. Quickshell only lists the files of the folder.

| part | role |
| --- | --- |
| `modules/ModuleList.js` | the modules there are, with the file that starts each |
| `modules/ShellModules.qml` | loads the modules that are on |
| `modules/Modules.qml` | what modules and windows have to know of each other at the start |
| `modules/<name>/` | one module |

A module that is turned on loads into the running shell. One that is turned off restarts the shell once the setting is saved (`SavedRestart`), because singletons and compiled parts stay loaded until the process ends.

A module reaches the rest through what it offers to any module:

- `LiquidRegistry.chromes` has the chrome window of each monitor. A `LiquidPanelGroup` adds panels to one, and the window treats them like its own: one panel is open at a time, a click outside closes it, it stays above fullscreen windows, and it is cut out where something else lies over it.
- A `LiquidDrawerHost` hangs a drawer from the bar of one monitor, next to the bar's own. It can bring a hidden bar into view, and open from the dot of the workspace on screen.
- `HyprlandService.stateRead` gives a module each new list of windows and monitors, so it needs no query of its own.
- `NotificationService.addSiteOpener()` lets a module open what it shows of the site that sent a notification.
- A module with `beforeWindows` makes the bar wait until it calls `Modules.prepared()`, for up to a second. The settings are read too late for that, so `Modules` reads the switches from the file itself.
- Windows of its own, IPC targets and shortcuts are declared in the module.

Settings are the exception. They stay in `config/schema.json`, so that a module can be found and turned on while it is off.

`tests/test_modules.py` fails when a file outside a module uses one of its types. `debug/` is loaded in the same way, by the environment and not by a setting.

## Workspace preview

The module `modules/workspacePreview/`. `WorkspacePreviewHost` adds one to each monitor's chrome window, with a stage where a picture grows and a cover for the workspace being left. `services/PreviewService.qml` holds what only the preview needs of Hyprland. The dots in the bar and the preview each read `MonitorWorkspaces`, so either works without the other.

A workspace chosen in the workspace preview grows across the chrome surface from its picture, in the host's stage: above the panels, below the bar, and over the area windows can use. A picture of the workspace being left covers the same area below the panels, on the host's cover, so Hyprland switches underneath at once: the growing picture shows its windows live, and keys go to them. `WorkspaceGrowth` decides when to cover, to switch and to let go. It counts the window's frames to know that Hyprland has shown the cover before it switches, because animations run on a timer of their own and get ahead of a slow graphics card. The preview closes at once for input but `lingers` in view until the picture covers it, and then `vanish()` removes it without motion. Where a cover is not possible, from a workspace without a number or before its pictures are there, the switch waits until the growing picture hides it, and until then the choice can be taken back. A fullscreen window would hide the chrome surface on its usual layer, so on the way to one the surface moves to the `overlay` layer first, and the bar slides away at the end. Hyprland switches without its own animation, which `PreviewService.switchInstantly()` turns off for that one switch. The Lua code that turns it off also sets a timer inside Hyprland that restores it, so a shell that ends in between leaves nothing behind.

Hyprland tells windows on hidden workspaces that they are suspended, and most then stop drawing. For live pictures in the preview, `PreviewService.wakeWindows()` resizes such windows by nothing, which takes that back as a side effect in Hyprland 0.57. A pseudo-tiled window would lose the size it remembers, so it is tiled for that moment. Hyprland does not say which windows are pseudo-tiled. They are found by the change of size, so one that fits its tile exactly stays tiled. A live `ScreencopyView` then gives them the frame events to keep drawing. Every change of workspace suspends them again, so the preview repeats it while it is open. Where a Hyprland version no longer does this, the pictures stand still.

Every picture of a window takes graphics memory, which no memory limit of the system covers. `PreviewLogic.windows()` therefore leaves out windows of almost no size and marks with `pictured` those that fit within a fixed number of pixels for each monitor, the ones used last first. The others show only their background. Sizes of pictures and wallpapers come from the monitor and never from the surface, which has none while it is mapped.

## Lock screen

The module `lock` has two parts. `LockModule` runs in the shell, where it makes the lock button use the module's command and, at the start, brings the lock back when Hyprland is locked and nothing covers it. The lock itself is another program, `lock.qml`, so that it does not end, reload or crash with the shell.

Hyprland does the locking. A program asks for it through `ext-session-lock`, and from then on Hyprland shows only what that program draws and sends keys to nothing else. When the program ends without opening the lock, Hyprland stays locked. A crash therefore never opens the session. What remains to be prevented is a session that nobody can open.

| part | role |
| --- | --- |
| `lock.sh` | the command: starts the service, waits until the screens are covered, and replaces a lock that failed |
| `LockProgram` | the program: one surface per monitor, its signs of life, and its end |
| `LockState` | what was typed and what there is to say, shared by the monitors |
| `PasswordCheck`, `FaceCheck` | one login check each, which run side by side |
| `LockInput` | keys and pointer of one monitor, without a look of its own |
| `PlainLook` | the picture; it uses nothing of the shell |

`lock.sh` runs the program in a systemd service named after the Hyprland instance, which has these rules:

- The service ends only when Hyprland says that the session is open, and not when the program says so. For any other end a new program starts, after 0.2 s at first and after 5 s at most.
- A new program after a failure draws without the graphics card, reads no settings and never starts the camera.
- Hyprland refuses a second lock by default. `misc:allow_session_lock_restore` is on only while a new program takes over from one that failed. Another lock screen that is still running is left alone, because it could open the session after it was replaced.
- A program that never covered anything is tried three times, also when it hangs. The command then fails with a notification, since locking later would surprise whoever uses the computer.
- The program tells systemd every 20 s that it works, and one that is silent for a minute is replaced. It also ends when something else has opened the session.
- It does not reload when its files change, has no IPC commands, and cannot use more than 2 GiB of memory.

Only a `Success` from one of the two checks opens the lock. The password goes through `system-auth`, and the face through `modules/lock/pam/face`, which holds only howdy. A face that is recognized while a password is being typed opens the lock only with Enter, and only for ten seconds. Opening by itself would send the rest of the password to the window below.

## Web panels

The module `modules/web/`. The shell is a small Wayland compositor for the browsers of its web panels. A page is a surface of the browser, drawn as an item in the chrome window like any other content, so it moves, fades and is cut off with the panel.

| part | role |
| --- | --- |
| `WebModule.qml` | starts the module, with its windows, IPC target and shortcuts |
| `native/webhost/` | the QML module `MinishellWebHost`: the compositor, its one screen, keyboard, pointer, clipboard and cursors |
| `WebPanels.qml` | which panel is open and where, the shortcuts' behavior, and building the module |
| `WebScreen.qml` | the module's use from QML, loaded only once it is built |
| `WebBrowser.qml` | one browser process per profile, its restarts |
| `WebPage.qml` | the window of one page and its size |
| `WebDrawers.qml` and below | a drawer for each used edge, a pane for each panel, and the view of a page |
| `browser/` | the script that starts a browser, its extension and the fixes for single sites |

`MinishellWebHost` uses private interfaces of Qt and has to be built for the installed version, so `native/build.sh --if-needed` runs before it is loaded. Without a panel it is neither built nor loaded.

- The nested screen belongs to no window and stays for the whole session. Chromium ends when a screen goes away while it binds it, so pages must not get a screen per monitor. The window that shows a page drives the screen's frame clock, which gives the page the monitor's refresh rate.
- Qt looks for a screen that belongs to the window an item is in. It finds none, so `WebView` hands the screen to each view, and to the menus and questions that a browser opens over its page. A surface without a screen gets no picture.
- The nested screen has a whole scale, and `MinishellWebHost` tells browsers the monitor's exact one beside it, so they draw each display pixel once. Qt sizes the views by the whole scale, and `WebSurfaceItem` scales them back. `WebPanelLogic.pageArea()` gives a page a size and place of whole display pixels, which can leave its margins a little wider than elsewhere.
- A view exists only while its panel can be seen. A hidden page gets no frame events, so it stops drawing. Only the open page is told that it is active, which lets the others notify.
- A panel can open on one monitor while it still closes on another. The new view becomes the one whose frames the page waits for, and the old one keeps its last picture.
- Qt keeps one texture for each picture of a page, so the windows of all monitors have to share theirs. `MinishellWebHost` sets that up, and only for windows created after it. The chrome windows therefore wait for it at the start, for up to a second, and are mapped anew when it was built later than that. This needs OpenGL, the default.
- Chromium names its windows after the address they were started with, and `WebBrowser.take()` gives a window to the page it was asked for by that. A browser is asked for one page at a time, so a window whose name was written another way still finds its page.
- `end()` closes the browsers' windows and waits for up to three seconds before the shell goes. Browsers write down new logins only when they end in order.
- Quickshell still uses a layer surface after telling its window a new size, so `ChromeWindow.remap()` never unmaps it from within a change of size.
- `followFocus()` keeps the nested screen's keyboard on the page that has the shell's. The session's clipboard is read when a page gets the keyboard, and never before, because reading it makes the shell wait for the program that copied.
- `MinishellWebHost` moves what is dragged out of a page itself. Qt's items would look for the target on a screen of their window, and there is none. Qt speaks version 1 of that protocol, which cannot say what a drop may do, so a browser refuses drops inside a page.
- What a browser starts itself, such as a mail program, goes through `browser/bin/xdg-open`, which runs it on the session's screen.
- A browser that ends is started again after a growing delay. After four quick ends in a row it stays off until its panel is opened.
- A panel under a notification or an indicator's drawer is cut out where that lies over it, with the joins to the bar. The pages are drawn above the liquid field, so they would cover it otherwise.
- The volume readout and the critical notifications are `RaisedSurface`s: when a panel opens, they are mapped again to lie above the chrome.

An instance with `MINISHELL_ISOLATED=1` has no web panels, because it would open its pages in the browsers of the session's shell. `MINISHELL_WEB_DATA` gives it a directory of its own and with it panels, and `MINISHELL_WEB_ARGUMENTS` adds arguments for the browser.

## Monitors

Each `Variants` delegate is created for one screen, and its surfaces keep that screen's name as `monitorName`. `LiquidRegistry` routes requests by it. When a monitor goes away, Qt moves its windows onto another screen until Quickshell destroys them; routing by the window's current screen would then send that screen's requests to the dying surfaces. `tests/run-live.py --hotplug` adds, removes and flaps a headless output to check this.

## Liquid chrome

Every shell surface is drawn into one signed distance field per monitor instead of as separate rectangles. Each surface is a rounded rectangle; neighbours are combined with a circular smooth union, so they fuse into a single body when they come within the fusion radius and separate cleanly when they move apart.

The smooth union is the circular one, not a polynomial. For two surfaces meeting at a right angle its zero set solves `(k - a)^2 + (k - b)^2 = k^2`, a circle of radius `k` centred `k` from each surface and tangent to both. So the join radius **is** the fillet radius in pixels, directly comparable with any drawn corner radius. A polynomial smooth minimum has no such radius to match, which is why this one is worth the extra `length()`.

Three settings give the resting curves:

| setting | what it shapes |
| --- | --- |
| `corners.radius` | the display's corners: the masks, where the field is clipped, and the bar's corners against the side edges |
| `liquid.surfaceRadius` | a surface's own free corners, the ones that touch nothing |
| `liquid.morphRadius` | every contact: surface to surface, surface to bar, surface to screen edge |

Rounding a corner and joining it to something are competing treatments, so the corners on an attached or held side are square and only the free ones are round.

The outline lives in `shaders/outline.glsl`, which `liquid.frag` paints and `bar-mask.frag` cuts out of the bar. `ShaderEffect` cannot bind array uniforms, so each of the eight shapes has three named `vec4` uniforms: its box, its corner radii and its joins. The joins hold the radius to other shapes, the radius to the screen edges beside it, its pull on the bar's edge, and what it is attached to.

A panel is joined to the bar, or to the edge it hangs from, before the pair is joined to the edges beside it. That order is load bearing: joining each of them separately and taking the nearest leaves a crease where the three meet in a corner. The bar is measured at every pixel, because the joins of its panels reach further than its own and would otherwise be cut off below it.

### Panel motion

`liquid/PanelMotion.js` holds how every panel moves, and nothing else does. It works in distances from the attached edge (`start` and `end` along it, `travel` away from it), so the same code serves all four edges, and it is plain JavaScript, so `tests/tst_panelmotion.qml` can run it frame by frame.

- `aim` sends the panel to its open size or back to its trigger on springs, keeping any speed it has. `resize` takes an open panel to another size on the controls' layout curve, in step with content that changes with it.
- `outline` derives every radius from the visible depth. Opening, closing and reversing therefore pass through the same shapes, and no rule takes over from another on the way.
- The sides lead and the depth follows. A join adds depth to a panel shallower than its radius, so the panel's own edge is set back by that much and exactly `depth` shows.
- The content level follows the width, not a clock. The pull on the bar's edge follows the panel's speed on a slower spring.

`LiquidContainer` steps one state object per panel from a `FrameAnimation` and writes each property once per frame. The state is changed in place, because objects created every frame slow the frames after them. `shell.qml` also sets `QV4_GC_TIMELIMIT=0`: Qt's incremental collector falls behind during steady animation, and an open and close cost up to twice as much after some twenty repeats.

### Presentation foundation

`LiquidContainer` adds lifecycle, stable content sizing, motion, and input policy to a `LiquidShape`. `LiquidDrawer` places it on a screen edge or the bar and bleeds its frame through every display edge it touches.

A drawer is a persistent feature surface. It grows out of its edge over content that is already at its final place, and stays open until the user closes it. Independent drawers can stay open together.

A drawer is one declaration inside the per-monitor `ChromeWindow`:

```qml
LiquidDrawer {
    presentationId: "notifications"
    edge: LiquidDrawer.Edge.Right
    alignment: Qt.AlignTop
    open: NotificationsState.open
    contentWidth: 320
    contentHeight: 480

    NotificationsView {
        anchors.fill: parent
    }
}
```

The surface's `contactY` is the lower edge of its bar. A top drawer hangs from it, a side drawer aligned to the top starts below it, and both join the bar without setting anything. With a transparent bar background it is `0`: a top drawer then hangs from the screen edge and covers the bar controls beneath it, while the reserved bar height stays the same. A solid bar stays above every shape, so its controls stay visible and clickable.

`emergeFrom` is the position along the edge the panel comes from, such as the icon that opened it, and `emergeWidth` how wide it is there. Without `emergeFrom` it comes from its middle, or from the side it is held by. A side that touches a screen edge or the bar never moves.

`open` is requested state. `phase` reports `Closed`, `Preparing`, `Opening`, `Open`, `Switching`, or `Closing`; `presented`, `transitioning`, and `interactive` expose the corresponding visual state. Content takes pointer input only while `acceptsContentInput` holds: from the moment it is readable, since it is at its final place from the start, and while an open frame resizes. A drawer group also waits for a slide between panes to end. Until then an invisible shield swallows the input, so controls keep their enabled look while the frame moves. `show()`, `hide()`, and `toggle()` provide an imperative API when `open` is not bound to external state. For a bound `open`, update that state instead; assigning through the methods replaces the binding. `visible` is owned by the container so an ordinary closing shape remains mounted until its animation finishes.

### Linked drawers

`LiquidDrawerGroup` is one edge-attached presentation with several `LiquidDrawerPane` views. Switching panes keeps its painted frame open and morphs it to the selected pane's size; unrelated drawers and other groups remain independent. It uses one shader and input slot regardless of how many panes it contains.

```qml
LiquidDrawerGroup {
    id: menu
    presentationId: "menu"
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignRight

    LiquidDrawerPane {
        paneId: "activity"
        paneWidth: 280
        paneHeight: 200
        ActivityView { anchors.fill: parent }
    }
    LiquidDrawerPane {
        paneId: "devices"
        implicitWidth: 360
        implicitHeight: 240
        DevicesView { anchors.fill: parent }
    }
}
// From a header control: menu.showPane("devices", triggerCenterX)
```

`showPane(id, triggerX, transition?)` selects and opens; `selectedPaneId` is also bindable for externally owned state. `activePaneId` reports the displayed view and `contentSwitching` reports its content transition. Each pane has a unique `paneId`. Positive `paneWidth` and `paneHeight` request explicit dimensions; otherwise that pane's implicit dimensions are used, with the usual fallback and monitor bounds. The selected pane can resize while open; a pane that animates its own size moves the frame with it frame by frame, and other size changes ease the frame. If no ID is selected, `show()` opens the first pane. Invalid selections do not replace the displayed pane; duplicate IDs warn and the first wins. Imperative selection assigns `selectedPaneId`, so update external state instead when it is bound.

`contentTransition` defaults to `LiquidDrawerGroup.ContentTransition.Slide`, a short slide with a crossfade. `Fade` crossfades in place, and either can be passed as the third `showPane()` argument for one selection. For `Slide`, the old and new trigger X positions, supplied to `showPane()` or bound via each pane's optional `triggerPosition`, determine direction; declaration order is the fallback. Each pane carries its own motion, so any number can be on their way out, and one that is called back returns from where it is. The drawer resizes in the same time as the slide. The group has no dismissal policy of its own. `LiquidDismissal` adds the one for drawers opened from the bar: it follows how the drawer was opened, where the pointer is and whether a text field is used, and emits `dismissed`. While its `capturesOutside` is set, the surface takes input across the screen and reports pointer movement to `pointerMoved()`. A popup without it can use `pointerInside`, `typing` and `releaseKeyboard()`. Setting `duration` to zero disables both motions.

### Modal drawers

`LiquidModalSurface` is a per-monitor overlay-layer host for ordinary `LiquidDrawer` or `LiquidDrawerGroup` declarations. It has its own liquid field, so modal shapes do not fuse with the bar in the chrome window. Opening a modal drawer shows the backdrop and captures outside clicks on **every monitor**, keeping the display corner masks above the backdrop; the drawer stays edge-attached on its own monitor. The host has `backdropColor`, `backdropOpacity`, `backdropBlur`, and `dismissOnOutsideClick` (default `true`) properties. Global `liquid.backdropColor`, `liquid.backdropOpacity`, `liquid.backdropBlur`, and `liquid.backdropBlurRadius` settings provide their defaults; the host also has `backdropBlurRadius`. A zero-opacity backdrop still captures outside input.

With `backdropBlur`, each host captures one still frame of its monitor when a modal opens and blurs it under the backdrop. `LiquidBackdropBlur` runs a two-pass Gaussian shader at half resolution, so the radius grows from zero without blending in the sharp frame. The frame replaces the screen at once, and only the blur and the dimming animate, together, on the drawer motion curve. They take the active drawer's duration unless `liquid.backdropCustomDuration` is on; then `liquid.backdropDuration` sets it. Hosts can also set `backdropDuration` directly. On close they ease out over the frame, which then gives way to the live screen in one step. Content stays hidden until the capture arrives, so the frame never contains the modal itself; a capture that fails within 250 ms leaves the plain backdrop. Because the frame is still, content behind an open modal does not update until it closes.

```qml
Variants {
    model: Quickshell.screens

    LiquidModalSurface {
        dismissOnOutsideClick: true

        LiquidDrawer {
            presentationId: "power"
            edge: LiquidDrawer.Edge.Right
            contentWidth: 340
            contentHeight: 240
            PowerView { anchors.fill: parent }
        }
    }
}
// Open via LiquidRegistry.show("power", monitorName).
```

The overlay hosts map while any modal drawer is requested or presented, and unmap shortly after the last one closes. With `backdropBlur` on the Vulkan backend, they stay mapped while idle, transparent and click-through: with several monitors, unmapping windows that drew the blur stalls Qt's Vulkan renderer for several seconds. The host with a drawer takes keyboard focus. It takes it exclusively for 100 ms and then holds it on demand, because Hyprland withholds pointer input from every other surface while a layer holds exclusive focus; outside clicks on the other monitors would otherwise never arrive. Escape closes all active modal drawers. An outside click closes click-away modal drawers; persistent modals remain open. Outside clicks are consumed even when dismissal is disabled or the backdrop is invisible. Other drawers underneath keep their state. Use the host's `showPresentation(drawer)` or `LiquidRegistry.show(id, monitorName)` when coordinating multiple modal drawers; one at a time is presented per monitor. A non-modal drawer remains click-through outside its own frame and cannot both observe and forward the same Wayland click, so click-away dismissal with same-click pass-through is not supported.

### Sizing and overflow

Positive `contentWidth` and `contentHeight` values are deterministic. `-1` opts an axis into implicit measurement before reveal; measurements include all direct content children and their offsets. An unusable size logs a warning and uses the container fallback. `followImplicitSize` is opt-in because stable sizes avoid accidental motion when content changes. Drawer content stays within its monitor even when an inset or offset exceeds the available space; opening waits for a nonzero scene size.

Content is laid out at its resolved final size and place, and `LiquidContentMask` cuts it to the frame while the panel moves. A drawer's frame extends beyond the screen edges it touches while `contentRect` remains entirely visible.

`liquid.motionDuration` sets the pace of the panel springs, and zero disables transition motion. Resizes and pane switches take the controls' layout duration, or less if this is shorter. Each presentation's `duration` property defaults to it and can be overridden locally.

### Input and monitors

Presentations take input through a rectangular region clipped to their current on-screen frame; rounded transparent corners are not pixel-masked. Presentation state belongs to each monitor. Local controls open the drawer in their own `ChromeWindow`; registry calls without an explicit screen target Hyprland's focused monitor instead of mirroring state onto every display. Presentation IDs must be unique per monitor; duplicates warn and the first declaration is routed.

Closed declarations do not consume shader or input slots. Each field supports at most eight concurrently painted shapes because its shader uniforms are statically declared. Across the chrome and modal fields, at most eight painted shapes and eight input regions are budgeted per monitor. An active modal reserves one of each; the chrome capacity drops to seven and any omitted shapes are logged. Input-only shapes such as a transparent bar consume an input slot but not a painted slot. Shapes omitted from painting never receive input.

### The display outline

`theme/ScreenShape.qml` is the display's outline. The corner masks fill its complement and the field clips to it, so the two cannot disagree, and any surface reaching a corner takes that radius. The display is always rounded; there is no square case to carry.

The field is clipped a little **past** the outline, by `fieldBleed`. The masks and the field antialias the same arc separately, and two complementary alpha ramps do not add up to full coverage: at a half covered pixel a quarter of the background still shows through, which draws a hairline along every corner. Growing the field under the opaque masks removes it. The bleed offsets the whole boundary rather than shrinking the radius, because a smaller radius converges on the same arc at its ends, where it meets the straight edges, and leaves the seam there.

Surfaces also fuse with the screen edges without any visible frame. An edge takes part in the field twice and draws nothing of its own:

- the region outside the display joins the smooth union, so a surface reaching an edge grows a concave fillet into it, while that region's own body stays off screen;
- the display outline then clips the result, so chrome never spills into a corner.

Both use the same rectangle, and that is load bearing. A fillet against the edge region is an arc tangent to that region's boundary; because the clip cuts at the same place, the arc is still tangent at the last pixel kept, and the join meets the edge smoothly. Insetting or inflating either rectangle cuts the arc short of its tangent point and the join breaks into a visible kink: two pixels of inflation leaves the curve meeting the edge about 20 degrees off tangent at a fusion radius of 32.

This is why no border element is needed to animate against. The bar's top corners come from the outline clip, and its lower corners are its own join to the side edges at the display's corner radius.

### Parts

| file in `liquid/` | role |
| --- | --- |
| `PanelMotion.js` | how a panel moves and what outline it has, for every edge |
| `LiquidGeometry.js` | placement on an edge, as pure functions |
| `LiquidShape.qml` | one painted rectangle with its joins |
| `LiquidContainer.qml` | a panel's lifecycle, content size, motion clock and input |
| `LiquidDrawer.qml` | placement on a screen edge or the bar |
| `LiquidDrawerGroup.qml`, `LiquidDrawerPane.qml` | linked views in one drawer, and the slide between them |
| `LiquidDismissal.qml` | decides when a drawer opened from the bar closes by itself |
| `LiquidContentMask.qml` | cuts moving content to its frame |
| `LiquidCanvas.qml` | paints the field |
| `LiquidSurface.qml` | ties painting, input and stacking together per monitor |
| `LiquidModalSurface.qml` | hosts modal drawers in an overlay field of their own |
| `LiquidBarMask.qml` | hides bar controls under shapes that cover a transparent bar |
