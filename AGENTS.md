# Working on minishell

A Quickshell (QML) shell for Hyprland. The interface should feel like one calm, continuous surface: panels grow out of the bar or a screen edge, and similar things look and move the same way everywhere.

`CLAUDE.md` is a symlink to this file. Edit only `AGENTS.md`.

## Read before you start

- UI, motion or interaction work: [docs/style-guide.md](docs/style-guide.md). It describes the design we are building towards. [Where the code stands](docs/style-guide.md#where-the-code-stands) lists what the code does not do yet.
- Controls and their contract: [UI components](docs/development.md#ui-components).
- Windows, rendering and the liquid layer as they work today: [docs/architecture.md](docs/architecture.md).

When the code and the style guide disagree, new work follows the guide. Do not migrate existing code as a side effect of another task, and do not copy an old pattern because it is nearby.

## Rules for UI work

1. Start from what exists. Look in `ui/components/`, `liquid/` and `theme/` before writing a new control, surface or animation.
2. Feature code supplies content and state. Panel geometry, opening and closing, and content fades belong to shared code, and `liquid/PanelMotion.js` alone decides how a panel moves. If a panel needs its own animation to look right, fix the shared one.
3. Take colors from `tokens`, sizes and timing from `UiMetrics`, and text styles from `UiText`. A literal color, duration or easing in feature code needs a reason.
4. Animate every visible state change with the shared motion. Pick it by [what the change means](docs/style-guide.md#which-motion-to-use), and guard it with `UiMetrics.animate`. A changed setting applies at once and never animates.
5. Leave a transition that works well alone. Consistency does not mean identical.
6. Every animation can be reversed at any moment and continues from where it is.
7. Add no instructional captions, and no text that repeats a state the controls already show.
8. Do not bring back an idea listed under [Ruled out](docs/style-guide.md#ruled-out). Ask before building on one listed under [Not settled](docs/style-guide.md#not-settled).

If a request conflicts with the guide, say so and ask. Do not quietly add a second style.

## Where code goes

| folder | holds |
| --- | --- |
| `theme/` | colors, sizes, spacing and shared timing |
| `liquid/` | surfaces: panel shape, motion, content reveal, painting and input |
| `ui/components/` | controls that know nothing about a feature or service |
| `ui/drawers/`, `ui/bar/`, `ui/liquid/` | features composed from the above: panels, bar indicators, the OSD |
| `ui/settings/` | the settings window, built from `config/schema.json` |
| `services/` | system state and actions; logic worth testing sits in `.js` files beside them |
| `windows/` | one file per Wayland surface |

Extend a shared component when the new case has the same role. Create one when a second place needs it, or when it hides behavior that is easy to get wrong. Add a property only for a use that exists now.

## Working safely

- The shell reloads when its files change, so editing the checkout it runs from changes the live desktop. Use a [separate worktree](docs/development.md#working-on-the-shell-you-use) for anything beyond a small, complete edit.
- After editing a shader or a `.glsl` file it includes, run `make shaders` and restart the shell. A reload keeps the old shader.
- Never move the pointer or trigger real power, network or pairing actions to test something. Use IPC, the UI gallery or offscreen tests.
- Try a new kind of motion in a prototype outside the shell first, and compare it with the current one at normal speed.

## Before you finish

- `make check` passes. `make fmt` fixes formatting.
- New logic and new component states have tests.
- For motion, watch it on screen: opening, closing, reversing halfway and switching quickly. Tests do not see a crease in the outline. Report frame timing for anything that changes the shader or runs every frame ([Measuring](docs/development.md#measuring)).
- Update the style guide in the same change when a decision is settled or a gap is closed.
- Say what you ran and what you only read.
