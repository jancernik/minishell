# UI style guide

The design minishell is built towards: how it looks, moves and responds, and how to add to it without starting over. It describes the target. Three sections keep that honest:

- [Not settled](#not-settled) lists ideas still being decided.
- [Ruled out](#ruled-out) lists ideas that were tried or discussed and dropped.
- [Where the code stands](#where-the-code-stands) lists what the shell does not do yet.

Everything else here is settled. [development.md](development.md#ui-components) documents each control, and [architecture.md](architecture.md) documents how the current code works.

## Principles

1. One surface. The bar and the panels attached to it read as a single body, during the movement as well as at the end.
2. Restraint. The interface is quiet until something needs attention. An effect stays only if the interaction would be harder to follow without it.
3. Continuity. Nothing jumps, appears at full size or changes speed suddenly. Everything can be interrupted.
4. Sameness. Things with the same role look, move and respond the same way. A difference tells the user something.
5. Earned cost. Smooth and simple wins over rich and slow.

The Dynamic Island is the reference for how a shape grows, connects and settles. It is not a reference for looks.

## Visual design

Surfaces are black and flat, with light text and very few accents. Color carries meaning: `attention` for something waiting, `danger` for destructive or failed. State shows through fill, icon and dimming before color.

Values come from the theme. These are the defaults:

| what | value | source |
| --- | --- | --- |
| display corners | 15 px | `Theme.cornerRadius` |
| panel corners | 24 px | `Theme.surfaceRadius` |
| join between a panel and the bar or an edge | 32 px | `Theme.morphRadius` |
| cards, buttons and fields, icon tiles | 10, 8, 6 px | `UiMetrics.cardRadius`, `radius`, `iconRadius` |
| panel padding | 22 px | `UiMetrics.drawerPadding` |
| gap between blocks, between rows | 8, 6 px | `UiMetrics.gap`, `rowGap` |
| pointer target, visible button height | 44, 34 px | `UiMetrics.minimumTarget`, `buttonVisualHeight` |

- Radii shrink going inwards: panel, card, control. A child is never rounder than its parent, apart from round parts such as switches and slider handles.
- Content keeps even margins to the panel on every side.
- Text uses a `UiText` variant. A larger number, such as the battery level, is an exception for the single most important value in a panel.
- Numbers that change use tabular digits, and their column fits the widest value so nothing shifts.
- Prefer wide and short panels over tall and narrow ones. Long lists scroll inside the panel.
- Icons come from `IconGlyphs.js` through `UiIcon`.

Text states facts the controls cannot show, such as "Connecting…" or a wrong password. It does not explain how to use the panel, repeat a switch that is visibly off, or show a value the system does not provide.

## Motion

### Which motion to use

| change | motion |
| --- | --- |
| color, opacity, icon | `UiColorMotion` or `UiNumberMotion`, 180 ms (`controlDuration`) |
| position, size, rows making room | `UiNumberMotion` with `layoutDuration`, 260 ms |
| a panel opening or closing | the shared panel springs, with content that [fades in place](#content-inside-a-panel) |
| moving between views in an open panel | the [directional slide](#moving-between-views), 260 ms |
| swapping content that has no order | a crossfade in place |
| a changed setting | none, it applies at once |

A selection slides to its new place. Rows that open push their neighbors smoothly. Controls do not bounce.

### What every motion shares

Transitions differ because they mean different things. A panel opening says "this came from here". A slide says "this is next to that". They belong together because all of them:

- settle gently, with no overshoot in content or controls;
- finish in step with whatever moves alongside them;
- keep content at its real size and undistorted;
- continue from the current position and opacity when interrupted;
- take their timing from shared code.

Choose a motion by what the change means. Do not replace one that works well only to make it match another.

### Panels

A panel grows out of what opened it and returns there.

- The attached edge never moves. The free edges travel: from the trigger's width to full width, and away from the edge. A panel in a screen corner also keeps its side edge fixed.
- Width leads and depth follows, as overlapping parts of one movement. There are no stages with a pause between them.
- The join to the bar is present from the first visible pixel. It starts wide and tightens as the panel deepens, so there is no moment when a finished panel touches the bar.
- Every radius is a smooth function of how deep the panel is. Opening and closing pass through the same shapes. Rules that hand over from one to another, such as `min(a, b)`, cause visible jumps.
- The outline does not stretch or taper with speed, and content is never distorted.
- Closing is as finished as opening, and a little faster.
- Panels move on springs that keep their velocity when the target changes. Opening may overshoot by an amount you feel but do not notice. Closing does not overshoot.

The values below are for a duration setting of 450. The default, 385, plays them about 15% faster:

| spring | opening | closing |
| --- | --- | --- |
| depth: response, damping ratio | 0.42 s, 0.9 | 0.31 s, 1.0 |
| sides: response, damping ratio | 0.34 s, 1.0 | 0.40 s, 1.0 |

They live in `liquid/PanelMotion.js`, together with the radii, the bar's edge and the content fade. No other file decides how a panel moves. A change there reaches every panel on every edge, so check the corner panel, the notifications, the OSD and the power menu.

### The bar's edge

The bar's lower edge follows a fast panel by up to 3 px. It dips slightly as the panel opens, lifts as it closes, then settles flat on a slower spring (0.4 s, damping 0.8).

It happens for every panel that hangs from the bar and needs nothing from the panel. A bare screen edge has no visible edge to move, so nothing happens there. If it ever needs work for each new panel, remove it.

### Content inside a panel

This is how content appears and leaves when a panel opens and closes. It is the same for every panel, whatever it contains.

- Content is laid out at its final size and place from the start. The panel uncovers it and it never reflows.
- It fades in place, without moving, scaling or a mask of its own. The panel's outline is the only thing that cuts it.
- The fade follows the panel's width. It starts at about 60% of the final width and is complete by about 95%, slightly smoothed. It does not use a delay, so it stays right at any speed or panel size.
- Closing fades it quickly, so it is nearly gone after about 100 ms and nobody watches text being squeezed.
- Interrupted, it continues from its current opacity.
- It takes input as soon as it is readable, because it is already at its final place. Controls keep their enabled look while they wait.

### Moving between views

Views that sit side by side, such as the indicator panels, change with a short directional slide. `LiquidDrawerGroup` provides it as its default transition.

- The direction follows the triggers. Going to an indicator further right brings the new view in from the right, and the old one leaves to the left.
- Both views move the same short distance, 14% of the panel's width and between 24 and 48 px, while they crossfade. The distance suggests a direction. It does not carry the whole view across.
- It takes 260 ms and slows towards the end (`OutCubic`). It starts at once, because it answers a pointer that is already there and the panel already has room.
- The panel's change of size takes the same 260 ms and runs slightly ahead of the content, so a growing panel has room for the view that arrives.
- Going back halfway returns both views from where they are. Going on to a third view, or closing, lets the others finish leaving.

The panel springs are slower than the slide, so an open panel that resizes for a new view does not use them.

Use the slide only when the views have an order the user can see. Without one, crossfade in place, as the notification popups and the notification center do. Views behind a segmented control also crossfade, because the selection already slides and shows the direction. The views of a centered panel stay around its middle while its size changes, so both sides move alike. The OSD scrolls its messages vertically and is a readout of its own.

## Interaction

- The control that opens a panel also closes it.
- While an indicator panel is open, clicking another indicator switches to it. The panel changes size in place and does not close first. Hovering does not switch, because the way down to a panel crosses other indicators.
- Escape closes. A panel opened with the pointer also closes 400 ms after the pointer leaves it and its trigger. Only the pointer's own movement counts: a panel that shrinks away from under it stays. One opened by keyboard or touch stays until it is dismissed or a tap or click lands outside, and so does one with a text field in use.
- Nothing moves under the pointer on its own. A list that gains rows while the pointer is on it takes them in once the pointer leaves, unless they are critical.
- An action that is hard to undo asks on its own button with `UiConfirm`. A double click never confirms, and the question stays while the pointer is on it.
- Hovering changes a control's fill. It does not change its size or the panel's shape.
- Secondary actions sit in the row, behind a chevron that shows on hover and opens the row. At most one row in a list is open.
- Every pointer action has a keyboard path, with the shared focus ring.
- One web panel is open at a time, and it gives way to any other panel on its monitor, as they give way to it. Passive messages, such as popups and the volume, lie on top and close nothing.
- A panel that hangs from the bar moves with it when the bar comes or goes, and keeps its content's size.
- A shortcut that opens a web panel shows it only while held, when held for longer than a tap.
- When a panel moves to another monitor, it opens there at once while the old one still closes.
- Opening a panel never starts expensive work such as a Bluetooth or Wi-Fi scan.
- Modals are for decisions that interrupt, such as the power menu. Everything else is a panel.

## Building with the system

### What to reuse

| need | use |
| --- | --- |
| a panel on a screen edge | `LiquidDrawer` |
| closing a panel opened from the bar | `LiquidDismissal` |
| several views sharing one panel | `LiquidDrawerGroup` and `LiquidDrawerPane` |
| a modal | `LiquidModalSurface` around a drawer |
| the layout of a panel | `UiDrawerPage` |
| views behind a segmented control | `UiViewStack` and `UiStackPage` |
| a list that changes | `UiSectionList` and `UiListSection` |
| a row, a row that opens | `UiStatusRow`, `UiDisclosureRow` |
| a level such as volume | `UiLevelRow` |
| a button | `UiButton` with a variant, or `UiIconButton` |
| a second click before an action | `UiConfirm` |
| a bar indicator | `BarIcon` and a mapping in `IndicatorLogic.js` |

### What a panel declares

A panel says where it attaches, what opened it, whether it is open and what it contains. Everything else is inherited: outline, springs, joins, the bar's edge, content fade and input. A panel under an icon in the bar is this much:

```qml
LiquidDrawer {
    presentationId: "calendar"
    edge: LiquidDrawer.Edge.Top
    alignment: Qt.AlignHCenter
    emergeFrom: clockCenter
    contentWidth: page.implicitWidth
    contentHeight: page.implicitHeight

    UiDrawerPage {
        id: page
        anchors.fill: parent
    }
}
```

It does not mention a duration, a radius, an opacity or the bar.

If a new panel needs more than that, the shared code is missing something. Add it there, with a default that leaves other panels unchanged.

### Extend, create or leave

- Same role with a different look or part: extend the component, usually with a variant.
- Same pattern in a second place: extract it, and move both places to it.
- One use, simple: keep it in the feature, built from shared parts.
- Two uses that only look alike today: leave them apart.

Prefer a few small parts that combine over one part with many switches. Make something a user setting when people would reasonably want it different, such as a radius, a duration or turning an effect off. Internal constants stay in code.

### Does a new interaction fit?

Build it when every answer is yes:

1. Is there no existing component or motion that already does this?
2. Can you see where it comes from, and does it go back there?
3. Does it read as one movement at normal speed?
4. Can it be reversed halfway without a jump?
5. Would the interaction be harder to follow without it?
6. Can the next feature get it for free?

Judge it at normal speed. Slow motion is for finding faults. If two versions look the same at normal speed, keep the simpler one.

## Performance

- Animations hold the display's refresh rate with no late frames. At 120 Hz a frame has 8.3 ms.
- An idle shell draws nothing. Animation timers stop when the movement ends.
- Compute a moving shape on plain values and publish each property once per frame. Writing QML properties several times per frame re-runs every binding that reads them.
- A closed panel costs nothing. Its items bind to its own state and not to values that change while another panel moves.
- Avoid creating objects in per-frame code. Uncollected garbage makes later frames slower.
- Every window costs memory and a render thread, so a new one needs a reason.
- Compare by measurement, alternate the versions and repeat them. [development.md](development.md#measuring) lists the tools and [performance.md](performance.md) the reference numbers.

## Not settled

Do not present these as decided, and ask before building on them.

| topic | current thinking |
| --- | --- |
| notification panel size | Wide and short is decided. 460 × 440 px is a trial size. |
| a picture that grows into the workspace it shows | On trial in the workspace preview. It takes `UiMetrics.expansionDuration` on `expansionCurve`, which starts gently because so much of the screen moves. The panel it comes from stays still and goes unseen once the picture covers it. |
| a button that grows into its own menu | Worth a prototype when a panel needs a menu. |
| drawing only the area around the shapes | May help on laptops. Not measured. |

## Ruled out

| idea | reason |
| --- | --- |
| strong liquid deformation: tapering, sagging or stretching outlines | too aggressive, and shapes turned pointy |
| a glass look | not the style we want |
| a border around the screen for panels to push against | adds permanent clutter, and the bar's edge gives the same effect |
| an edge reaction at the bottom or on a bare edge | shows only as a dark smear |
| an edge that always bulges towards the panel | makes closing look like two steps |
| panels that slide in at full size | they look like separate surfaces touching the bar |
| content that scales with the panel | draws attention to the content's own movement |
| a mask or drift on content as a panel opens | too subtle to notice, so not worth the code |
| fading the old view out before the new one arrives | loses the sense of direction the slide gives |
| shapes that swell on hover | movement without information |
| right-click menus in panels | replaced by rows that open |

Staggered rows, blurred content and transitions made for one panel were left out for the same reason: they add movement without making anything clearer.

A ruled out idea can return with a new reason. Say what changed.

## Where the code stands

The motion, morphing and content transitions described here are implemented. Remove a line below when its gap is closed.

| target | today | belongs in |
| --- | --- | --- |
| views behind a segmented control and in a drawer share one part | `UiStackPage` has its own crossfade next to `LiquidDrawerPane` | `ui/components/`, if a third place needs it |

## Changing this guide

Record a decision when it is made: move it out of Not settled into the section it belongs to, or into Ruled out with a short reason. Describe behavior a reader can check. Leave out history, and keep values in one place.
