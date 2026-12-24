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
| modal host (`minishell-modal`) | overlay | full screen | while a modal is open |

The settings window is an ordinary window. A hidden surface releases its graphics device, so the OSD and modal hosts cost nothing while idle. Every mapped surface costs a render thread and graphics resources whatever its size, so the two corners of an edge share one strip, transparent and click-through between them.

The corner masks sit on the overlay layer so that the display looks rounded even over fullscreen games. Hyprland can hand a fullscreen game's frames straight to the display ("direct scanout") and let it tear for lower latency only when nothing is drawn above it, so any overlay surface, the corners included, rules both out on that monitor. Hyprland reports the reason in `hyprctl monitors -j` (`directScanoutBlockedBy`, `tearingBlockedBy`). While both are off in Hyprland's configuration, the corners cost nothing extra; with them on, the trade is a compositing pass per frame, well under a millisecond on a desktop GPU, against rounded corners over games.

### Layer details

The chrome surface covers the whole screen on the layer-shell `top` layer, reserves no space, and has an input region covering only its shapes, so every pointer event that misses a surface passes through. Fullscreen windows may cover it, except while the bar peeks; the surface then moves to the `overlay` layer. The passive OSD has its own `overlay` layer surface with an empty input region, so it remains visible over fullscreen windows without bringing the bar along. It is unmapped when idle; the chrome surface yields one shape slot while it is shown to keep the per-monitor budget at eight.

The bar's height is reserved by a separate one-pixel strut on the `bottom` layer. Its surface size never changes, so adjusting the bar height moves the reservation without resizing a layer surface.

The corner strips use the `overlay` layer, reserve no space, and have empty input regions. Hyprland therefore keeps them above ordinary fullscreen windows while pointer input passes through them.

Each surface sets a stable namespace for window rules: `minishell-chrome` for the chrome surface, `minishell-osd` for the passive overlay, `minishell-modal` for the modal overlay, `minishell-bar-strut` for the strut, and `minishell-screen-corner` for the corner strips. The shell blurs the modal backdrop itself, so a Hyprland layer blur rule on `minishell-modal` is not needed; its blur cannot fade out. The modal overlays are unmapped when idle, unless `backdropBlur` is on with the Vulkan backend.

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

## Monitors

Each `Variants` delegate is created for one screen, and its surfaces keep that screen's name as `monitorName`. `LiquidRegistry` routes requests by it. When a monitor goes away, Qt moves its windows onto another screen until Quickshell destroys them; routing by the window's current screen would then send that screen's requests to the dying surfaces. `tests/run-live.py --hotplug` adds, removes and flaps a headless output to check this.

## Liquid chrome

Every shell surface is drawn into one signed distance field per monitor instead of as separate rectangles. Each surface is a rounded rectangle; neighbours are combined with a circular smooth union, so they fuse into a single body when they come within the fusion radius and separate cleanly when they move apart.

The smooth union is the circular one, not a polynomial. For two surfaces meeting at a right angle its zero set solves `(k - a)^2 + (k - b)^2 = k^2`, a circle of radius `k` centred `k` from each surface and tangent to both. So the join radius **is** the fillet radius in pixels, directly comparable with any drawn corner radius.

Three radii control the rendered curves independently:

| setting | what it shapes |
| --- | --- |
| `corners.radius` | the display's corners: the masks, where the field is clipped, and the bar's corners against the side edges |
| `liquid.surfaceRadius` | a surface's own free corners, the ones that touch nothing |
| `liquid.morphRadius` | every contact: surface to surface, surface to bar, surface to screen edge |

The drawer's default `cornerBleed` follows the surface radius so rounded corners can extend past a touched edge. Its default `parkDistance` follows the morph radius so the closed frame stays beyond a join's reach. Both can be overridden per drawer.

**Every contact requests one radius.** Meeting another surface, meeting the bar and
meeting a screen edge use `liquid.morphRadius`. Screen-edge joins have a thickness
backstop described below. The bar is treated as a side of the screen, so approaching
it and approaching an edge use the same field geometry.

Where the **bar** runs into the left and right screen edges, the curve is drawn as
geometry rather than as a join in the field, at the display's corner radius, so it matches
the corner directly above it. It sits under the field, so the bar's own fill covers the
join between them, and it takes no part in morphing. The bar therefore sets
`joinsScreenEdges: false` and the field leaves those corners alone rather than shaping them
a second time.

This is deliberate, and it is the only way both requirements hold at once. Every contact
sharing one radius and edge contacts matching the display's corners are incompatible
whenever the two settings differ: capping edge contacts at the corner radius makes touching
a side differ from touching the bar. Taking the bar's edge corners out of the field
entirely removes the conflict, at the price of those corners not morphing.

A screen-edge join reaches its radius past the surface it curves out of, so it cannot be
deeper than that surface is thick without flaring down the edge. Its effective radius is
clamped to the surface's smaller dimension. Surface-to-surface fusion uses the configured
radius without that edge-specific backstop.

Rounding a corner and joining it to something are competing treatments. Structurally buried
corners are therefore declared square: the full-width bar squares all four, and a drawer
squares the two on its attached edge. A drawer inset from that edge regains its free corner
radii continuously as its frame moves away. With a solid bar, any drawer touching the bar's
bottom edge also squares its top corners at contact. Other free corners keep their radii
while approaching or crossing a screen edge; the field union and display clip take over.

A polynomial smooth minimum would not have this property. Its join is not a circular arc and has no radius to match against, which is why this one is worth the extra `length()`.

A moving surface stretches along its direction of travel and compresses across it at constant area, then settles on a damped spring. The deformation is a symmetric 2x2 matrix carried into the shader as its inverse and exposed to QML as `deformMatrix`, so ordinary content can ride the same distortion. Content and input regions stay separate from the field; the shader only paints the background.

### Presentation foundation

`LiquidContainer` adds lifecycle, stable content sizing, clipped overflow, motion, and input policy to a `LiquidShape`. `LiquidDrawer` specializes it for screen-edge placement and bleeds its frame through every display edge it touches.

A drawer is a persistent feature surface. It slides a final-size content viewport in from one display edge and stays open until the user closes it. Independent drawers can stay open together.

A drawer is one declaration inside the per-monitor `ChromeWindow`:

```qml
LiquidDrawer {
    presentationId: "notifications"
    edge: LiquidDrawer.Edge.Right
    alignment: Qt.AlignTop
    topContactY: Theme.barSolid ? Theme.barHeight : 0
    offset: Theme.barSolid ? Theme.barHeight : 0
    open: NotificationsState.open
    contentWidth: 320
    contentHeight: 480

    NotificationsView {
        anchors.fill: parent
    }
}
```

`topContactY` identifies a top contact line for corner shaping and defaults to the screen top (`0`); placement stays controlled by `inset` and `offset`. For a top drawer in this shell, set `inset` and `topContactY` to `Theme.barSolid ? Theme.barHeight : 0`. For start-aligned side drawers, use the same value for `offset` and `topContactY`. With a transparent bar background, a top drawer reaches the screen edge and covers bar controls beneath its footprint; the controls and reserved bar height are unchanged. With a solid bar, drawers attach below it and the bar stays above every shape, so its controls stay visible and clickable while a drawer's frame passes behind them.

`open` is requested state. `phase` reports `Closed`, `Preparing`, `Opening`, `Open`, `Switching`, or `Closing`; `presented`, `transitioning`, and `interactive` expose the corresponding visual state. Content takes pointer input only while `acceptsContentInput` holds: once open, including while an open frame resizes. A drawer group also waits for a slide between panes to end. Until then an invisible shield swallows the input, so controls keep their enabled look while the frame moves. `show()`, `hide()`, and `toggle()` provide an imperative API when `open` is not bound to external state. For a bound `open`, update that state instead; assigning through the methods replaces the binding. `visible` is owned by the container so an ordinary closing shape remains mounted until its animation finishes.

### Linked drawers

`LiquidDrawerGroup` is one edge-attached presentation with several `LiquidDrawerPane` views. Switching panes keeps its painted frame open and morphs it to the selected pane's size; unrelated drawers and other groups remain independent. It uses one shader and input slot regardless of how many panes it contains.

```qml
LiquidDrawerGroup {
    id: menu
    presentationId: "menu"
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignRight
    inset: Theme.barSolid ? Theme.barHeight : 0
    topContactY: inset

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

`contentTransition` defaults to `LiquidDrawerGroup.ContentTransition.Slide`; pass `Fade`, `ScrollDown`, or `ScrollUp` as the third `showPane()` argument for one selection. `Fade` crossfades without moving the content. `ScrollDown` and `ScrollUp` move the next view completely down or up through a clipped content viewport, with no opacity fade. For `Slide`, the old and new header trigger X positions, supplied to `showPane()` or bound via each pane's optional `triggerPosition`, determine direction; declaration order is the fallback. `contentSlideAxis` chooses horizontal (default) or vertical for short slides. The drawer frame stays at its configured edge/alignment and keeps morphing independently. The group has no dismissal policy; a hover-triggered menu can use `pointerInside` to keep it open. Opening from closed does not switch between panes. Setting `duration` to zero disables both motions.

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

The painted frame, content viewport, and content layout are separate. Content is always laid out at its resolved final size and clipped to the animated frame. A drawer can extend its frame by `cornerBleed` beyond the screen while `contentRect` remains entirely visible. This lets drawers reveal full-size content without reflow. `clipContent` defaults to true.

`liquid.motionDuration` is the global geometry duration. Setting it to zero disables transition motion. Each presentation's `duration` property defaults to that value and can be overridden locally.

### Input and monitors

Presentations take input through a rectangular region clipped to their current on-screen frame; rounded transparent corners are not pixel-masked. Presentation state belongs to each monitor. Local controls open the drawer in their own `ChromeWindow`; registry calls without an explicit screen target Hyprland's focused monitor instead of mirroring state onto every display. Presentation IDs must be unique per monitor; duplicates warn and the first declaration is routed.

Closed declarations do not consume shader or input slots. Each field supports at most eight concurrently painted shapes because its shader uniforms are statically declared. Across the chrome and modal fields, at most eight painted shapes and eight input regions are budgeted per monitor. An active modal reserves one of each; the chrome capacity drops to seven and any omitted shapes are logged. Input-only shapes such as a transparent bar consume an input slot but not a painted slot. Shapes omitted from painting never receive input.

### The display outline

`theme/ScreenShape.qml` is the display's outline. The corner masks fill its complement and the field clips to it, so the two cannot disagree, and any surface reaching a corner takes that radius. The display is always rounded; there is no square case to carry.

The field is clipped a little **past** the outline, by `fieldBleed`. The masks and the field antialias the same arc separately, and two complementary alpha ramps do not add up to full coverage: at a half covered pixel a quarter of the background still shows through, which draws a hairline along every corner. Growing the field under the opaque masks removes it. The bleed offsets the whole boundary rather than shrinking the radius, because a smaller radius converges on the same arc at its ends, where it meets the straight edges, and leaves the seam there.

Surfaces also fuse with the screen edge without any visible frame. The edge takes part in the field twice and draws nothing of its own:

- the region outside the display joins the smooth union, so a surface reaching an edge grows a concave fillet into it, while that region's own body stays off screen;
- the display outline then clips the result, so chrome never spills into a corner.

Both use the same rectangle, and that is load bearing. A fillet against the edge region is an arc tangent to that region's boundary; because the clip cuts at the same place, the arc is still tangent at the last pixel kept, and the join meets the edge smoothly. Insetting or inflating either rectangle cuts the arc short of its tangent point and the join breaks into a visible kink: two pixels of inflation leaves the curve meeting the edge about 20 degrees off tangent at a fusion radius of 32.

This is why no border element is needed to animate against. The bar's top corners come from the outline clip, and the geometry beneath the field curves its bottom edge into the side edges at the display's corner radius.

### Parts

`liquid/LiquidShape.qml` is the low-level rounded rectangle and deformation spring. `LiquidContainer.qml` owns presentation state and separates frame geometry from the stable content viewport. Opening and closing move on the spring; an open surface that resizes moves on the controls' layout curve and duration, so content sliding to make room stays inside the frame. `LiquidDrawer.qml` calculates screen-edge placement; `LiquidDrawerGroup.qml` and `LiquidDrawerPane.qml` add linked views on one drawer. `LiquidCanvas.qml` paints the field, and `LiquidSurface.qml` ties painting, input, and stacking together per monitor. `LiquidModalSurface.qml` hosts modal presentations in an isolated overlay field. A narrow shader mask hides bar controls where higher liquid shapes cover them without repainting the whole screen.

The field holds at most eight active shapes. `ShaderEffect` cannot bind array uniforms, so each shape occupies three named `vec4` uniforms.
