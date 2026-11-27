-- OpenBot Agent Dock (right edge, macOS dock style).
--
-- OpenBot draws the dock in its own window: transparent, frameless and
-- floating. Without a rule, the window belongs to the workspace it was born on
-- and stays behind other windows. With `pin` the dock shows on every workspace
-- and is drawn above regular windows, which is what it needs to work like the
-- Mac dock.
--
-- The match uses `float` to reach only the app's floating windows: the main
-- OpenBot window is not floating and keeps normal tiling.
--
-- `no_shadow` avoids the compositor shadow around a transparent panel.
-- `border_size = 0` removes the default frame Hyprland draws.
-- `no_blur = true` stops the compositor from blurring the window's empty area.
-- `rounding = 0` avoids phantom rounded corners on the transparent window.
-- `no_dim = true` prevents dimming when the window loses focus.
-- `no_anim = true` turns off animations on the dock's transparent window.
-- `no_follow_mouse = true`: with input:follow_mouse = 1, hovering the pointer gave focus to the
-- dock and every focus change repainted the transparent window (black flash). The rule
-- removes only focus-on-hover; a click still focuses, and the dock chat accepts the keyboard.
-- `decorate = false`: Hyprland treats the X11 dock as a regular window; without this, Omarchy's floating
-- workspace mode (Super+L) puts the hyprbars title bar on it.
-- `focus_on_activate = false` (on both rules): a click on the dock's transparent area lands on the
-- dock, and OpenBot then asks to activate its main window. With Omarchy's global
-- `misc:focus_on_activate = true`, Hyprland obeyed and jumped to the workspace where OpenBot was
-- open. Omarchy uses the same per-app rule for Telegram.
o.window({ class = "^(openbot)$", float = true }, {
  focus_on_activate = false,
  pin = true,
  no_shadow = true,
  border_size = 0,
  no_blur = true,
  rounding = 0,
  no_dim = true,
  no_anim = true,
  no_follow_mouse = true,
  decorate = false,
})

-- OpenBot's main window (the one that does not float): it processes the dock's
-- clicks and feeds its chat. On an off-screen workspace, Hyprland stops
-- rendering it and its Chromium freezes, so the dock bots only responded on the
-- workspace where OpenBot was. `render_unfocused` keeps that window receiving
-- frames even when it is off-screen.
o.window({ class = "^(openbot)$", float = false }, {
  render_unfocused = true,
  focus_on_activate = false,
})
