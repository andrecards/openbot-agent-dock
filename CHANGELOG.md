# Changelog

[English](CHANGELOG.md) · [Português (Brasil)](CHANGELOG.pt-BR.md)

Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and versioning follows [SemVer](https://semver.org/).

## [Unreleased]

### Fixed
- `install.sh --uninstall` only rewrites `hyprland.lua` when it contains the plugin's lines, and writes the new content back into the same file, so its owner, mode and ACL are kept (marketplace review, omacom/omarchy-plugin-marketplace#15710). The temporary copy is private (`mktemp`).
- `install.sh` left the widget disabled: the running shell had not scanned the plugin it had just copied, so enabling it failed and the error was hidden. It now runs `omarchy-shell shell rescanPlugins` first and prints the manual command if enabling still fails. Uninstall also rescans, and the removed `omarchy bar remove` command is no longer called (disabling the plugin takes it off the bar).

### Added
- `NOTICE`: the OpenBot icons in `icons/` keep OpenBot's license (PolyForm Noncommercial 1.0.0) and its required notices; README license section points to it.
- Hyprland rule: `focus_on_activate = false` for OpenBot's windows. A click near the dock reached OpenBot's main window (even on another workspace), OpenBot asked to activate it, and Omarchy's global `misc:focus_on_activate = true` made Hyprland jump to OpenBot's workspace and move the cursor there. Measured: the jump happened without the rule and not with it (2 activation requests).

### Changed
- Known issues re-tested on Hyprland 0.57.2, XWayland 24.1.15 and OpenBot 0.78.0 (2026-11-27). The black flash did not show up (0 black frames in 2,875 frames at 60 fps) and is no longer listed as open. Clicks on the transparent area still do not reach native Wayland apps below the dock; they do reach OpenBot's own window. Without the Hyprland rule the dock stays on one workspace.

### Added
- README in English (`README.md`) and Portuguese (`README.pt-BR.md`), with a language selector, a screenshot gallery (`docs/screenshots/`) and a known-issues section: the black flash still open, the Omarchy theme not yet fully applied, clicks that do not pass through the transparent area and other limitations.

### Changed
- Marketplace preparation: `manifest.json` and plugin files moved to the repository root; the plugin ID changes from `admin.openbot-dock` to `io.github.andrecards.openbot-dock` (re-apply the widget in the bar after updating); internal reports removed from `docs/`.
- English is now the default language of the whole project: manifest, scripts, Hyprland rule, comments, messages, `CHANGELOG.md`, `CONTRIBUTING.md` and `docs/ARCHITECTURE.md`. Portuguese versions are kept as `*.pt-BR.md`. The widget interface follows the system language (`i18n/en.json`, `i18n/pt-BR.json`) and falls back to English.

### Known issue: fix ready in OpenBot
- Lost clicks near the dock (transparent area of the 562×512 window): fixed in OpenBot's code, not in the plugin. On the `fix/xwayland-agent-dock` branch of the clone, the dock window is the size of the dock at rest (6×118 px on the edge strip) and grows only while the dock is in use or moving. Measured on Hyprland 0.56.2 (scale 1.25) with a Wayland app under the dock area: the app received the pointer at 6 of 6 points with the fix, against 2 of 6 on the official 0.68.0. Also verified on the final build: dock chat with a real keyboard, dragging the dock and changing "Dock size" (the window stays full for 2 s during fast size changes and then fits again). With this, the Hyprland "clickthrough" patch and the `openbot-dock-inputshape.py` helper were discarded.
- Test tooling: `ydotoold` can stay active without moving the cursor (virtual device stuck since login); `systemctl --user restart ydotool` fixes it. Check with `hyprctl cursorpos` before measuring.

## [1.5.1] - 2026-11-11

### Fixed
- "Omarchy" palette for themes in Omarchy's old format (`color0`..`color15`, `selection_background`, no `muted`/`selection`): the generator used to fail on them; now the missing neutral tones (surface, border, secondary text, frame) are computed by mixing the background with the text. Tested on the 26 installed themes (23 from the system and 3 from the user, light and dark): all generate a valid palette.
- `openbot-omarchy-palette.py [colors.toml] [output.json]` accepts a theme and a destination for tests, without changing the system theme.

## [1.5.0] - 2026-11-11

### Added
- Dock theme: **System** and **Default** buttons in the widget panel. "System" selects OpenBot's "Omarchy" palette; "Default" goes back to the app's dark theme. Switching restarts OpenBot once (it only reads the palette choice at startup).
- `plugin/openbot-omarchy-palette.py`: generates `~/.config/OpenBot/themes/omarchy.json` from the current Omarchy theme's `colors.toml` (12 colors + light/dark, atomic write). OpenBot watches that folder and applies the palette live.
- `hooks/theme-set.d/openbot-palette`: Omarchy hook that regenerates the palette on every theme change; installed and removed by `install.sh`.
- `openbot-dock-ctl.sh theme-system` / `theme-default`, and `theme=` in `status`.

### Known issue (in OpenBot / XWayland, not in the plugin)
- Clicks on the transparent area around the dock do not reach the apps below: the dock window (562×512) is larger than the visible part, and Hyprland delivers the pointer to the whole XWayland surface. Copying the visible X11 shape to the input shape was tested and does not solve it, because XWayland does not pass the input shape on to the Wayland surface.

## [1.4.0] - 2026-11-11

### Fixed
- Focus jumping to the dock on hover: with `input:follow_mouse = 1`, Hyprland gave focus to the dock window on every hover. The `hypr/openbot-dock.lua` rule now has `no_follow_mouse = true` (removes only focus-on-hover; `no_focus` was discarded because it stopped the dock chat from receiving the keyboard).
- Dock bots only responded on the workspace where OpenBot's main window was: Hyprland does not render off-screen windows, and the main window is what processes the dock actions. New rule with `render_unfocused = true` for the main window only.

### Removed
- `--enable-transparent-visuals` flag from `openbot-dock-ctl.sh`: it does not exist in OpenBot's Chromium 152 and had no effect. Transparency comes from X11 depth 32, chosen by Chromium when Hyprland owns `_NET_WM_CM_S0`.

### Known issues (in OpenBot, not in the plugin)
- **OpenBot 0.68.0, when changing "Dock size"** (OpenBot settings, slider): while the slider is dragged, the dock flashes black. The app changes the real X11 window size at every step, and on XWayland each new size starts with a black buffer until Chromium paints. It goes away as soon as the slider is released; with a fixed size, the dock is stable. No Hyprland rule avoids this. Reported in [nightly-labs/openbot#7780](https://github.com/nightly-labs/openbot/issues/7780).
- **Flash in normal use: apparently fixed in 0.68.0.** With OpenBot 0.68.0, 340 dock-drag events produced no black frame (sampling about 5 captures/s); in 0.67.1, the first burst already produced the flash. 0.68.0 reworked the code that applies the dock shape (`#applyShape`, with zoom). Use OpenBot 0.68.0 or newer.
- Short black flash on the dock (and, sometimes, a black rectangle that only goes away when switching workspace). On X11, OpenBot clips the dock window with `setShape` on every input-region change (hover, chat, drag); Hyprland's XWayland does not clip the image by the shape, and the area outside the clip shows black until Chromium repaints. There is no possible fix from the compositor or the plugin; the dock does not exist on native Wayland (`aboveAppsWindowKind()` returns `null`). The fix has to come from OpenBot.

## [1.3.0] - 2026-11-11

### Fixed
- Opaque square black background on the dock at rest: the Hyprland compositor applied 2px borders, shadows and a glass blur effect over Electron's floating transparent window. The rule in `hypr/openbot-dock.lua` now explicitly zeroes borders (`border_size = 0`), blur (`no_blur = true`), rounding (`rounding = 0`), focus dimming (`no_dim = true`) and animations (`no_anim = true`).
- Preventing software rendering in Electron: the `openbot-dock-ctl.sh` script now proactively clears the GPU failure markers (`gpu-crash.json` and `gpu-start.json`) and passes the `--enable-transparent-visuals` flag when starting via XWayland, ensuring real 32-bit alpha transparency.

### Added
- Comparative technical documentation (`docs/RELATORIO_PROJETOS_OPENBOT_DOCK.md`) and a proposal for advanced improvements (`docs/PROPOSTA_MELHORIAS_CLAUDE.md`).

## [1.2.0] - 2026-11-11

### Added
- `island-off` and `island-on` in `openbot-dock-ctl.sh`, to turn OpenBot's
  **Dynamic Island** on and off. `status` now reports `island=on|off`.

### Fixed
- Empty black/translucent rectangle, with no content, showing at the top center
  of the screen and covering the bar's clock and date. It was OpenBot's
  **Dynamic Island** window — 614×380 at the app's 125% scale, that is 492×304
  on screen, anchored to the top edge. Outside macOS the island has nothing to
  show, but it is still a transparent window and takes up the bar strip.
- The Hyprland rule now declares `no_shadow`: OpenBot's floating windows are
  transparent panels and should not get a compositor shadow. The `no_border`
  field does **not** exist in a window rule (only in `workspace_rule`) and made
  Hyprland reject the whole rule with `unknown field`.

## [1.1.0] - 2026-11-11

### Added
- Official OpenBot icon in the bar, in SVG, with light and dark variants.
- Automatic icon switch according to the bar theme (black, blur and
  transparent), with a cross-fade.
- Architecture note explaining the three pieces of the dock (XWayland marker,
  Hyprland rule and app preference).

### Changed
- Icon drawn in QML replaced by the OpenBot logo.
- Main window focus now uses Hyprland 0.56's Lua dispatcher.
- "Open OpenBot" no longer closes the app when only the focus fails.

## [1.0.0] - 2026-11-10

### Added
- Bar widget with an Agent Dock control panel.
- `openbot-dock-ctl.sh` script with `status`, `open`, `dock-on`, `dock-off` and
  `restart`.
- IPC `io.github.andrecards.openbot-dock` (`toggle`, `dock`, `refresh`).
- Hyprland rule that pins the floating dock on all workspaces.
- Interface text in English and Portuguese.
