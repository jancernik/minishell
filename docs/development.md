# Developing minishell

Checks, tests, tools and conventions. The user guide is the [README](../README.md); the design is in [architecture.md](architecture.md).

For editor tooling, create an empty `.qmlls.ini` once before launching. Quickshell replaces it with a generated, machine-local symlink, so the file is ignored by Git.

## Working on the shell you use

The running shell reloads whenever a file under its directory changes, and a reload during a half-finished edit can break it. Develop in a separate Git worktree, for example `git worktree add ../minishell-dev`, and run it only when you mean to:

```sh
qs kill -p ~/minishell && ~/minishell-dev/run.sh     # try the worktree
~/minishell/run.sh --restart                          # back to the usual shell
```

A running shell cannot load an inline component (`component Name: …`) that is new in a file it has already loaded. It reports `Name is not a type` and keeps the previous version until it restarts. A new file in a folder it already uses fails the same way when it arrives together with the code that uses it. Bring the file in first, wait for the reload, then bring in the rest.

## Checks

Run `make check` before committing. It runs three steps, each also available as its own target, and changes no files:

- `make fmt-check` fails on unformatted QML, JavaScript, shell or Python files, and on lines above 120 characters. `make fmt` rewrites the files in place.
- `make lint` runs `qmllint` on every QML file, including the tests, `shellcheck` on the shell scripts and `ruff` on the Python scripts.
- `make test` runs `tests/run.sh`.

`make native` builds the compiled part of the web module, which the shell otherwise does itself when it is needed. `modules/web/native/webhost/plugins.qmltypes` describes its types to `qmllint` and is written by hand, so update it with the C++ code.

`make test-live` runs the live test with the hotplug checks, and `make shaders` rebakes the shaders.

Formatting uses Qt's `qmlformat` with `.qmlformat.ini`, `shfmt` with `.editorconfig`, and `ruff` with `ruff.toml`.

- `qmlformat` joins any expression you wrap by hand. Split long expressions into named properties, functions, or variables so each line stays under the limit.
- String literal contents do not count toward the limit, because a literal cannot be split without being joined again.
- Line wrapping is disabled because `qmlformat` 6.11 corrupts some files when it wraps.

`tools/lint.py` reads `.qmllint.ini`, which your editor's `qmlls` also uses. Any finding, including an info, fails the run.

- It rebuilds Quickshell's `qs` module tree in a temporary directory, so no shell needs to be running.
- Several installed Quickshell submodules omit `depends Quickshell` from their `qmldir`. The lint run adds it through an overlay on the import path.
- `qmllint` 6.12.1 reports an import of a module without types of its own, such as `Quickshell.Hyprland`, as failed. The overlay gives such modules a placeholder type.
- `qmlls` does not use that overlay. Until Quickshell ships the dependency, it reports the `GlobalShortcut` type in `shell.qml` and `Bluetooth.devices` in `ui/bar/BluetoothIcon.qml` as unresolved.

Suppress a lint check only on the affected line, and only when the cause is outside this repository. Put a comment above the line that states the cause. The current suppressions cover `PanelWindow`, whose type information is only an interface, `Bluetooth.defaultAdapter`, whose type is published without its namespace, and the `values` of Quickshell's object models, which `qmllint` cannot see.

## Tests

`tests/run.sh` runs the QML unit tests offscreen with Qt's `qmltestrunner`, together with the schema and baked-shader checks. No shell needs to run. Quickshell's own modules are compiled into `qs` and cannot load in `qmltestrunner`, so `tests/imports` holds small stand-ins: `Quickshell.Io` (`Process`, which tests end with `finish()`), PipeWire and the `qs.services` singletons the components read. Logic that a test should reach lives in `.js` files beside the QML that uses it (`ConfigLogic.js`, `NotificationLogic.js`, `OsdStatusLogic.js`, `HyprlandLogic.js` and the others).

`tests/run-live.py` starts a copy of the shell beside the running one under Hyprland and checks production gating, real animation, every edge and alignment, capacity, IPC, status files across a reload, and independent monitors. The copy is isolated: its own configuration, state and runtime directories, no global shortcuts (Hyprland gives each to one client) and no notification server (`MINISHELL_ISOLATED=1`). It still draws on the session's monitors. `--hotplug` also adds and removes a headless Hyprland output, which the session's shell sees too.

## Measuring

Compare changes by measurement:

- `tools/measure.py snapshot` reports a running instance's video memory, resident and pinned memory, threads, Vulkan devices, file descriptors and CPU use. `tools/measure.py cycle` opens and closes a presentation through IPC and reports the CPU per cycle and what grew. `--path` selects the instance by its shell directory.
- `tools/frametimes.py` reads frame timing from a log. Start the shell with `QT_LOGGING_RULES="qt.scenegraph.time.renderloop=true"` and prefix each log line with a fine timestamp; `qs log --log-times` keeps only whole seconds.

[performance.md](performance.md) holds the reference numbers and how they were taken.

## Settings schema

The window's pages come from the schema. The root `x-ui.pages` lists each page with its `id`, `title`, `icon` (an `IconGlyphs.js` name), and ordered `sections`. A section's `layout` is `rows` by default. Appearance also uses `swatches`, which shows color tiles grouped by `group`, and `wash`, which pairs `...Start` and `...End` colors and gives the section's boolean its own card.

Each visible setting is placed with `x-ui` keys:

- `page` and `section` (required) choose where it appears; `order` sorts it within the section.
- `card` groups settings of one section on one card. A setting without one gets its own card.
- `dependsOn` is a boolean setting path, or a list of them. The row is disabled unless any of them is on, and uses a lighter title.
- `unit` is shown inside number fields. `displayScale` converts the stored value for display, for example `100` to show `0.38` as `38 %`.
- `keywords` adds search terms. Search also matches titles, groups, sections, pages, and paths. `description` is used for the TOML comments only.

The control follows the type: a switch for booleans, segments for up to four options and a select for more, a slider with a number field for numbers, a color button that opens the shared picker, a font select for `control: "font"`, and a text field for other strings. The window uses the fixed `SettingsPalette`, so a broken shell palette can always be repaired. `ui/settings/SettingsModel.js` builds the sections and search results and is covered by `tests/tst_settingsmodel.qml`; `tests/check-ui-schema.py` checks every placement.

Tables that the user names, such as `[web.panels.chat]`, are an object with `additionalProperties` that describes one entry. A field in its `required` needs no `default`, and an entry without it is an error. The collection itself is placed with `page` and `section`, in a section with the layout `entries`. Its `x-ui` also takes an `icon`, `entryTitle` for one entry in button texts, and `entryDetail`, a text at the end of its row in which `{name}` is replaced. Read the entries with `Config.entries(path)`, which gives each with its name and all its fields.

### Add a setting

1. Add a leaf to `config/schema.json` with `type`, `default`, `title`, and `description`.
2. Place it with `x-ui` `page` and `section`, and add optional constraints and metadata such as `step`, `decimals`, `unit`, `optionLabels`, `card`, or `dependsOn`.
3. Read it from QML with `Config.boolValue`, `intValue`, `realValue`, or `stringValue`, usually through `Theme.qml`.

### Add a module

A new feature that someone could do without is a module, so that it costs nothing while it is off. [Modules](architecture.md#modules) describes how they work.

1. Create `modules/<name>/` with a `<Name>Module.qml` that starts everything.
2. Add it to `modules/ModuleList.js`, and import the folder in `modules/ShellModules.qml`.
3. Add its table to `config/schema.json`, on its own or inside that of the feature it extends, such as `workspaces.preview`. It needs a boolean `enabled` with the default `false`, first in its section of the settings page. The other settings in that section depend on it with `dependsOn`.
4. Keep everything that only the module uses in its folder. When it needs something from the shell that is not there yet, add it in a form that any module could use, without the module's name.
5. Put singletons into `modules/<name>/services/`. Tests of the module's components can then replace them with stand-ins in `tests/imports/`.

`tests/test_modules.py` checks the list, the setting and that nothing outside the folder uses its types.

## UI components

Every control in `ui/components/` follows one contract:

- Colors come from a `tokens` property that defaults to `UiPalette`. Pass `tokens: SettingsPalette` for the fixed default palette the settings window uses. Composite controls forward `tokens` to their parts.
- Text uses `UiText` variants: `heading`, `title`, `body`, `detail`, `section`, and `value`.
- Sizes come from `UiMetrics`: 44 px targets, 34 px visual shapes, and the shared radii.
- Disabled controls dim themselves to `UiMetrics.disabledOpacity`. Controls with overlapping parts (slider, switch, segmented) dim as one flattened layer, so the parts do not show through each other.
- Interactive controls carry the shared focus ring and `UiPointerCursor`, the shared pointing-hand cursor. A covering `MouseArea` sets the cursor even while disabled, so input shields, such as the liquid drawers' and `UiStackPage`'s, hide when they are not blocking.
- Every visible state change animates: fills and colors fade, selections slide, and content that opens, closes or moves eases into place. `UiColorMotion` and `UiNumberMotion` carry the shared timing and the liquid chrome's easing curve (`UiMetrics.motionCurve`); fades take `controlDuration`, moves and size changes `layoutDuration`. Transitions run only while `UiMetrics.animate` holds, so config changes never animate.

Controls are building blocks:

- `UiCard` groups rows with dividers.
- `UiSectionTitle` heads a section; with `heading` it is a drawer or page title. Its children sit on the right, such as a switch for the whole drawer.
- `UiStatusRow` and `UiSelectRow` share `UiRowContent`. Both are 62 px tall with a detail line, 48 px without one, and 44 px when `compact`. A row ends in its selection check, else `trailingItem` (any component, such as a progress bar), else `trailingIcon` before the `trailing` text. A `checkable` `UiStatusRow` is a toggle row: checked, it takes the selected fill and an active icon tile, without the check mark.
- `UiLevelRow` is an icon button, an optional label, a slider and the value, for volume and brightness. `muted` checks the icon button and dims the slider without disabling it; the value column fits the widest value so the slider never shifts.
- `UiLevelGraph` draws a level over time, such as battery charge: a line over a translucent area, shaded bands (for example, while plugged in) and labels under the plot. `LevelGraph.js` holds its geometry. It takes data and fetches none.
- `UiDisclosureRow` is a status row that opens to show content below it, under one fill, such as a device's actions or a password field. Give rows the same `UiExclusiveGroup` to keep at most one open. With `headerToggles` off, a click emits `activated` for the row's main action, and a chevron shown on hover, or the Menu key, opens it; `expandable: false` keeps a row without content closed.
- `UiSectionList` is a list of rows and `UiListSection` titles that animates as its keyed `entries` change: rows fade in and out under the rest, a new row fades in once the rows it pushes have made room, the rest slide, and a row that changes place glides above the rows it passes. `ListSync.js` brings its model to the entries with the fewest removes, moves and inserts.
- Checkable `UiButton`s take the hover fill while checked. `UiIconButton` crossfades when its icon changes. `UiIconTile.active` is the on state.
- `UiControlRow` pairs a title with a control on the right and shows an inline reset while `modified`.
- Input controls:
  - `UiSwitch` is the bare switch.
  - `UiSegmented` picks among a few short options; an option given as `{label, value, icon}` draws its icon before the label. Hover is tracked once for the control and drawn under the selection, so one option shows it at a time and it stays until the selection slides over.
  - `UiNumberField` accepts typed and stepped numbers with a unit.
  - `UiField` adds a search icon, clear button, and suffix. While `errorText` is set it takes the danger fill and shows the message below; compact fields leave the message to their owner, and `UiControlRow.errorText` shows it in place of the row's detail. `UiErrorMessage` is that icon and text.
  - `UiSelect`, `UiSlider`, and `UiColorButton` complete the set.
- `UiColorPicker` opens beside its button, and applies changes live. Colors are stored as `#rrggbb`, or `#aarrggbb` when translucent.
- `UiPopover` and `UiScrollBar` hold the shared popup and scrollbar looks.
- `UiViewStack` shows one `UiStackPage` at a time, such as the views behind a segmented control. Switching crossfades and can be reversed mid-fade; a page fading out keeps its look but takes no input, and the stack's height follows the current page.
- `UiDrawerPage` lays out a drawer: a `header`, then a content column that scrolls past `maximumHeight`. Its implicit height follows the content, and the column keeps room for focus rings inside the scroll clip. With `headerScrolls` on, wheel events over the header arrive as `headerScrolled`. The UI gallery uses it.
- `UiConfirm` asks before an action that is hard to undo, on the button itself. The first `ask(key)` puts the question and returns false, the second returns true. The second click of a double click does not count, and the question waits while `held`, which its owner sets while the pointer is on the button.
- `UiExclusiveGroup` keeps one item current, for example one revealed bar percentage. Entering another item swaps them in one step; `hold` delays the release when the pointer leaves.

Icons have one source. [`ui/components/IconGlyphs.js`](../ui/components/IconGlyphs.js) maps each name to its glyph, including indicator state variants such as `wifi-weak` or `battery-charging-40`; no other file contains glyphs. [`services/IndicatorLogic.js`](../services/IndicatorLogic.js) maps each indicator's state to an icon name, a dimmed flag, and for the battery a low flag; its `catalog()` lists every state for previews. Each bar indicator in `ui/bar/` reads its live state, lets the debug mock replace it, and passes the result to `BarIcon`. `BarIcon` is the shared slot: a fixed-width icon that crossfades between states, dims while its feature is off and takes the attention color while it needs attention. Its optional percentage slides in beside the icon in quiet tabular digits a step smaller than the clock; one shown only on hover takes the icon's place.

A new indicator needs a state mapping in `IndicatorLogic.js`, its glyphs in the registry, and a `BarIcon` that supplies the live state.

In a debug build, **UI gallery** in the debug panel opens a per-monitor liquid drawer with the real QML controls in local-only forms, network, sound, Bluetooth, notification, and session examples. These do not connect to system services or execute power actions. The gallery occupies a paint/input slot only while open. Open it on a named monitor through `qs ipc -p ~/minishell call liquid openPresentationOn debug-ui-components DP-1`. Use Settings / Appearance to edit colors or the active icon font while the gallery is visible.

## Editing shaders

Qt loads baked `.frag.qsb` files, not the GLSL sources. The `.glsl` files hold code the `.frag` files include. After editing a shader in `shaders/`, run `shaders/build.sh` and keep the baked result alongside it. Qt caches a compiled shader against its URL for the life of the process, so a baked change needs a full restart of the shell; a QML reload keeps serving the old one.

## Debug tools

Debug builds (`run.sh --debug`) load the `debug/` module; production never creates any of it. The bar and the chrome windows hold no debug code. `debug/DebugShell.qml` adds lab shapes to each chrome surface through a `LiquidShapeGroup`, a modal window per monitor for the modal previews, the `debug` IPC target, and the debug panel. The status icons read `Mock` values, which only apply in debug builds.

The debug panel floats on the overlay layer. Drag it by its header, and collapse it with the chevron. It acts on one monitor, chosen in its **Monitor** row when more than one is connected.

- **Lab** opens the edge drawer, the UI gallery, and the modal preview, and shows sample OSD levels and device messages. The linked drawer's **Overview**, **Geometry**, and **Motion** buttons open it under the bar; while it is open, hovering another button morphs it to that pane. Click the active button to close it. Edge and alignment for both drawer previews, modal click-away, the draggable field probe, and the capacity stress shapes are set here too.
- **Mock** replaces live Bluetooth, network, volume, and battery values on the bar.

Panel values are `debug.*` settings in `config.toml`. The Debug category is hidden from the settings window. Use **Modal backdrop opacity** under Liquid in Settings to try an invisible backdrop.

The panel and presentations can also be driven through IPC:

```sh
qs ipc -p ~/minishell call debug togglePanel
qs ipc -p ~/minishell call liquid togglePresentationOn debug-liquid-drawer DP-1
qs ipc -p ~/minishell call liquid openPresentationOn debug-liquid-modal-drawer DP-1
```

An empty monitor name targets the focused monitor.

Run `tests/run.sh` for reusable control states and keyboard behavior, deterministic drawer geometry, lifecycle, reversal, linked-pane switching, bar input occlusion, clipping, bounded sizing, shape math, paint/input capacity, schema, and baked-shader checks. The QML component tests use Qt 6 offscreen and do not require a running shell. Under Hyprland, `tests/run-live.py` adds production gating, real animation, zero-duration, all edge/alignment placements with solid and transparent bar backgrounds, zero contact radius, capacity stress, IPC, and independent monitor checks in isolated temporary configurations.
