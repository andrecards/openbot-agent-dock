# Architecture and decisions

[English](ARCHITECTURE.md) · [Português (Brasil)](ARCHITECTURE.pt-BR.md)

This document records **why** the plugin is the way it is. The code is small;
the knowledge that cost time is here.

## Principle: use OpenBot's dock, do not recreate it

The obvious path would be to draw a dock in QML on the Omarchy bar. It would be
a fake dock: without the real agents, without the work results and without the
behavior the app already implements.

OpenBot already draws a native **Agent Dock** in a transparent, frameless
window with `alwaysOnTop`, `hasShadow: false` and `skipTaskbar: true`
(`createAgentDockWindow` in the main bundle). The plugin only arranges the
conditions for that window to behave like the macOS dock.

## Piece 1 — XWayland

OpenBot itself relaunches on XWayland when it finds the marker:

```
~/.config/OpenBot/agent-dock-xwayland
```

Without it, on pure Wayland, the dock window does not stay above other apps.
`openbot-dock-ctl.sh dock-on` creates that file and restarts the app with
`--ozone-platform=x11`.

## Piece 2 — Hyprland rule

The dock window is born on one workspace and stays behind the others. The rule
`hypr/openbot-dock.lua` uses `pin`:

```lua
o.window({ class = "^(openbot)$", float = true }, { pin = true })
```

A detail that cost an investigation: inside `match`, the floating-window
criterion in Hyprland 0.56 is **`float`**, not `floating`. With `floating`, the
key is silently ignored and the rule applies to every OpenBot window. This was
confirmed with a controlled test using `tag` as a probe: on a tiling workspace,
`float = true` did not match the tiled window and `floating = true` did.

Practical consequence: only OpenBot's floating windows (dock and panels) get
`pin`; the main window stays in normal tiling.

## Piece 3 — App preference

The dock stores its configuration in Electron's `localStorage`, origin
`openbot-app://app`, key `openbot:agent-dock-preference`:

```json
{
  "shown": true,
  "placement": "screen",
  "display": { "kind": "window" },
  "edge": "right",
  "autoHide": true,
  "edgeStrip": true,
  "results": true,
  "offsets": [{ "displayId": 33, "offset": 0.3613 }]
}
```

`autoHide` makes the dock slide into the edge; `edgeStrip` leaves a thin visible
strip where it hides. Those two fields are the "appears when I hover" behavior.

This value lives inside a LevelDB the app keeps open. **Do not write to it from
outside**: the app keeps the database open and overwrites what it does not know.
The supported path is OpenBot's interface (Settings → Agent Dock).

`offsets` is the vertical offset per monitor, set by dragging the dock. So the
exact position is the user's responsibility, not the plugin's.

## The black rectangle at the top: Dynamic Island

Before any suspicion about the plugin, the symptom: a black, translucent,
empty rectangle at the **top center of the screen**, covering the bar's clock
and date, sometimes with a square edge showing at the side.

It was not the dock. It was OpenBot's **Dynamic Island**: the app simulates the
MacBook notch and, for that, creates a transparent window anchored to the top
edge:

```js
var DYNAMIC_ISLAND_WINDOW_SIZE = { width: 614, height: 380 };
```

At the monitor's 125% scale, that becomes 492×304 on screen. The geometry comes
from `MACBOOK_NOTCH_REFERENCE` (1512×982, notch 185×32) and the top is computed
in code: the window is always born flush against the top edge, with no option
to offset it.

Why it becomes a ghost rectangle on Linux:

1. There is no notch. The island has nothing useful to draw outside macOS.
2. The window is transparent, but it is still a window: Hyprland applies a
   shadow (and a frame, if the configuration asks for it) around an empty area.

The fix adopted is to turn the island off through the app's own preference:

```bash
openbot-dock-ctl.sh island-off
```

The file is `~/.config/OpenBot/openbot-dynamic-island-preference-v1.json`, read
at startup, which is why the script restarts the app when the value changes.
`island-on` deletes the file and goes back to OpenBot's default.

### The attempt that did not work

A first guess was to ask for `no_border` and `no_shadow` in the window rule.
`no_shadow` is valid, `no_border` is **not**: it only exists in
`workspace_rule`. Hyprland rejects the whole call with

```
hl.window_rule: unknown field 'no_border'
```

and the entire rule stops applying, including `pin`. Omarchy shows the error in
a strip at the top of the screen, which is easy to mistake for yet another
artifact.

`decorate = false` is also accepted, but in a controlled test the transparent
window started rendering black. It was left out.

## Bar icon

The OpenBot logo is a rounded tile with an inverted glyph. Since the Omarchy bar
changes color with its mode (black, blur and transparent), the widget loads both
SVG variants and switches by the luminance of the bar's foreground color
(`bar.barForeground`), with a 180 ms cross-fade:

- dark bar (black or blur) → white tile
- transparent bar (light background) → black tile

The SVG is rendered at its final size with a doubled `sourceSize`, so it does
not lose sharpness on HiDPI screens.

## OpenBot rendering

If the app's windows show black blocks, it fell back to the software renderer.
The marker `~/.config/OpenBot/gpu-start.json` turns the GPU off; deleting that
file while the app is closed makes OpenBot try the GPU again and, when it
works, it removes the marker itself.

After a GPU process failure (`GPU process launch failed`), the app writes
`~/.config/OpenBot/gpu-crash.json`. While that file exists, the app starts
without acceleration and transparent windows tend to come out black.

The `openbot-dock-ctl.sh` script clears the `gpu-crash.json` and
`gpu-start.json` markers before starting or restarting the app. The
`--enable-transparent-visuals` flag is **not used**: it does not exist in
OpenBot's Chromium 152. Chromium decides by itself on the alpha window (X11
depth 32) when a compositing manager owns `_NET_WM_CM_S0`, and Hyprland does.

The Hyprland window rule (`hypr/openbot-dock.lua`) turns off the border
(`border_size = 0`), blur (`no_blur = true`), rounding (`rounding = 0`),
dimming (`no_dim = true`) and animations (`no_anim = true`). It also has
`no_follow_mouse = true`: with `input:follow_mouse = 1`, Hyprland gave focus to
the dock on every pointer pass, and each focus change made Chromium repaint the
transparent window, which showed up as a black flash. A click still gives the
dock focus (`no_focus` would stop the dock chat from receiving the keyboard).

OpenBot's main window gets `render_unfocused = true`. It processes the dock's
actions (`agent-dock:action`) and feeds its chat; without this rule, Hyprland
stops rendering it when it is on an off-screen workspace, and the dock bots only
responded on the workspace where it was.

Both rules set `focus_on_activate = false`. A click on the dock's transparent
area can reach OpenBot's main window through the X server, even when that window
is on another workspace; OpenBot then asks to activate it (`urgent`), and with
Omarchy's global `misc:focus_on_activate = true` Hyprland jumped to OpenBot's
workspace. Omarchy uses the same per-app rule for Telegram.
