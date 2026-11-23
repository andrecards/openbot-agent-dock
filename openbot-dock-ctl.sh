#!/usr/bin/env bash
# Controls OpenBot and its Agent Dock from the bar widget.
#
# The OpenBot dock only floats above other windows when the app starts on
# XWayland. OpenBot itself stores that choice in the file
# ~/.config/OpenBot/agent-dock-xwayland: when the file exists, every start on
# Wayland relaunches the app with --ozone-platform=x11. This script turns that
# marker on and off and restarts the app the right way.
#
# Usage: openbot-dock-ctl.sh status|open|dock-on|dock-off|restart|island-off|island-on|theme-system|theme-default
#
# theme-system uses the "Omarchy" palette (generated from the current Omarchy
# theme into ~/.config/OpenBot/themes/omarchy.json); theme-default goes back to
# OpenBot's dark theme. OpenBot only reads the palette choice at startup, so the
# app is restarted if it is open. Changing the Omarchy theme while the palette
# is selected reaches the app live: it watches the themes/ folder.
#
# island-off turns off OpenBot's Dynamic Island. It is a transparent window of
# about 492x304 anchored at the top of the screen: outside macOS its content is
# empty, and Hyprland still draws a frame and shadow around it, which shows up
# as a ghost rectangle over other apps. Since the Omarchy bar already shows the
# agents' status, turning the island off loses no useful information.

set -uo pipefail

APP_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/OpenBot"
MARKER="$APP_DIR/agent-dock-xwayland"
ISLAND_PREF="$APP_DIR/openbot-dynamic-island-preference-v1.json"
APPEARANCE_PREF="$APP_DIR/openbot-appearance-preference-v1.json"
PALETTE_SCRIPT="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/openbot-omarchy-palette.py"
IMAGES_DIR="$HOME/.local/share/AppImages"

# The newest real AppImage (the broken 600-byte wrapper is left out).
find_appimage() {
  local found
  found=$(find "$IMAGES_DIR" -maxdepth 1 -type f -name 'OpenBot-*-x86_64.AppImage' -size +20M \
            -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
  if [[ -n $found && -x $found ]]; then
    printf '%s\n' "$found"
    return 0
  fi
  # Any other name the user may have given the file in the folder.
  found=$(find "$IMAGES_DIR" -maxdepth 1 -type f -iname 'openbot*.AppImage' -size +20M \
            -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
  [[ -n $found && -x $found ]] || return 1
  printf '%s\n' "$found"
}

app_running() {
  pgrep -x openbot >/dev/null 2>&1
}

app_version() {
  local img=${1:-}
  [[ -n $img ]] || return 0
  basename "$img" | sed -nE 's/^OpenBot-([0-9][0-9.]*)-x86_64\.AppImage$/\1/p'
}

above_apps() {
  [[ -f $MARKER ]] && echo 1 || echo 0
}

# on / off / unknown (missing file = the island is on by default in the app).
island_state() {
  [[ -f $ISLAND_PREF ]] || { echo on; return 0; }
  if command -v jq >/dev/null; then
    jq -r 'if (.enabled == false) then "off" else "on" end' "$ISLAND_PREF" 2>/dev/null || echo unknown
  else
    grep -q '"enabled"[[:space:]]*:[[:space:]]*false' "$ISLAND_PREF" && echo off || echo on
  fi
}

island_set() {
  local wanted=$1 changed=0
  [[ $(island_state) == "$wanted" ]] || changed=1
  if [[ $wanted == off ]]; then
    mkdir -p "$APP_DIR"
    cat > "$ISLAND_PREF" <<'JSON'
{"version":3,"enabled":false,"hapticsEnabled":false,"idleVisible":false,"additionalDisplaysEnabled":false,"widthPercent":100,"heightPercent":100,"serverVisibility":{},"newServersVisible":false}
JSON
    chmod 600 "$ISLAND_PREF"
  else
    rm -f "$ISLAND_PREF"
  fi
  # The preference is only read when the app starts.
  if [[ $changed -eq 1 ]]; then
    app_running && restart_app
  else
    echo "island=$wanted (already set, app was not restarted)"
  fi
}

launch_app() {
  local img=$1
  shift
  # setsid: the app must not die together with the process the widget spawned.
  setsid "$img" "$@" >/dev/null 2>&1 < /dev/null &
}

stop_app() {
  app_running || {
    rm -f "$APP_DIR"/Singleton* "$APP_DIR"/gpu-crash.json "$APP_DIR"/gpu-start.json 2>/dev/null
    return 0
  }
  pkill -x openbot 2>/dev/null
  local i
  for i in $(seq 1 60); do
    app_running || break
    sleep 0.1
  done
  if app_running; then
    pkill -9 -x openbot 2>/dev/null
    sleep 0.2
  fi
  # A forced shutdown leaves Electron's lock files pointing at a dead PID.
  # Always remove the GPU failure markers so the app does not fall back to software rendering.
  rm -f "$APP_DIR"/Singleton* "$APP_DIR"/gpu-crash.json "$APP_DIR"/gpu-start.json 2>/dev/null
}

start_app() {
  local img
  img=$(find_appimage) || { echo "appimage=missing"; exit 1; }
  rm -f "$APP_DIR"/gpu-crash.json "$APP_DIR"/gpu-start.json 2>/dev/null
  if [[ -f $MARKER ]]; then
    launch_app "$img" --ozone-platform=x11
  else
    launch_app "$img"
  fi
}

restart_app() {
  find_appimage >/dev/null || { echo "appimage=missing"; exit 1; }
  stop_app
  sleep 0.3
  start_app
}

# system = "Omarchy" palette; default = OpenBot's dark theme.
theme_state() {
  [[ -f $APPEARANCE_PREF ]] || { echo default; return 0; }
  jq -r 'if .palette == "omarchy" then "system" else "default" end' "$APPEARANCE_PREF" 2>/dev/null || echo default
}

theme_set() {
  local wanted=$1 filter tmp was_running=0
  if [[ $wanted == system ]]; then
    # Generate the palette before selecting it: without the file, OpenBot would have nothing to show.
    python3 -I "$PALETTE_SCRIPT" >/dev/null || { echo "theme=error (Omarchy palette not generated)"; exit 1; }
    filter='.palette = "omarchy"'
  else
    filter='.palette = null | .appearance = "dark"'
  fi
  if [[ $(theme_state) == "$wanted" ]]; then
    echo "theme=$wanted (already set, app was not restarted)"
    return 0
  fi
  # The app rewrites this file when the theme changes in it, so the write happens while it is closed.
  app_running && was_running=1
  ((was_running)) && stop_app
  mkdir -p "$APP_DIR"
  tmp=$(mktemp "$APP_DIR/.appearance.XXXXXX")
  if [[ -f $APPEARANCE_PREF ]]; then
    jq "$filter | .themeChosen = true" "$APPEARANCE_PREF" > "$tmp"
  else
    jq -n "{version: 1, appearance: \"dark\", transparentWindow: false, palette: null,
            chatBackgroundLight: null, chatBackgroundDark: null, themeChosen: true} | $filter" > "$tmp"
  fi || { rm -f "$tmp"; echo "theme=error (appearance preference unreadable)"; exit 1; }
  chmod 600 "$tmp"
  mv -f "$tmp" "$APPEARANCE_PREF"
  ((was_running)) && start_app
  return 0
}

focus_app() {
  local address
  # The main window is the one that does NOT float; the floating ones are the dock and the panel.
  address=$(hyprctl clients -j 2>/dev/null \
    | jq -r '.[] | select(.class == "openbot" and (.floating | not)) | .address' 2>/dev/null \
    | head -1)
  if [[ -n $address ]]; then
    # Hyprland 0.56+ uses Lua config: the dispatcher is an expression, not the old string form.
    hyprctl dispatch "hl.dsp.window.focus({window=\"address:$address\"})" >/dev/null 2>&1
    return 0
  fi
  return 1
}

status() {
  local img version
  img=$(find_appimage) || img=""
  version=$(app_version "$img")
  echo "running=$(app_running && echo 1 || echo 0)"
  echo "above_apps=$(above_apps)"
  echo "island=$(island_state)"
  echo "theme=$(theme_state)"
  echo "version=$version"
  echo "appimage=$img"
}

case "${1:-status}" in
  status)
    status
    ;;
  open)
    if app_running; then
      focus_app || true
    else
      find_appimage >/dev/null || { echo "OpenBot not found in $IMAGES_DIR"; exit 1; }
      start_app
    fi
    ;;
  dock-on)
    mkdir -p "$APP_DIR"
    : > "$MARKER"
    rm -f "$APP_DIR"/gpu-crash.json "$APP_DIR"/gpu-start.json 2>/dev/null
    restart_app
    status
    ;;
  dock-off)
    rm -f "$MARKER"
    if app_running; then
      restart_app
    fi
    status
    ;;
  restart)
    restart_app
    status
    ;;
  island-off)
    island_set off
    status
    ;;
  island-on)
    island_set on
    status
    ;;
  theme-system)
    theme_set system
    status
    ;;
  theme-default)
    theme_set default
    status
    ;;
  *)
    echo "usage: $(basename "$0") status|open|dock-on|dock-off|restart|island-off|island-on|theme-system|theme-default" >&2
    exit 2
    ;;
esac
