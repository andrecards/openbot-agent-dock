#!/usr/bin/env bash
# Installs (or removes) the OpenBot Dock widget in the Omarchy Shell.
#
# What it does:
#   1. copies the plugin to ~/.config/omarchy/plugins/io.github.andrecards.openbot-dock
#   2. installs the Hyprland rule at ~/.config/hypr/openbot-dock.lua
#   3. makes sure require("hypr.openbot-dock") is in hyprland.lua (idempotent)
#   4. installs the Omarchy theme hook (OpenBot's "Omarchy" palette)
#   5. enables the widget in the right section of the bar
#   6. restarts the shell
#
# Usage:
#   ./install.sh              install
#   ./install.sh --uninstall  remove the plugin, the rule and the bar widget
#   ./install.sh --no-restart install without restarting the shell

set -uo pipefail

PLUGIN_ID="io.github.andrecards.openbot-dock"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
PLUGIN_DIR="$CONFIG/omarchy/plugins/$PLUGIN_ID"
HYPR_DIR="$CONFIG/hypr"
RULE_FILE="$HYPR_DIR/openbot-dock.lua"
HYPR_CONFIG="$HYPR_DIR/hyprland.lua"
REQUIRE_LINE='require("hypr.openbot-dock")'
HOOK_FILE="$CONFIG/omarchy/hooks/theme-set.d/openbot-palette"

UNINSTALL=0
RESTART=1

for arg in "$@"; do
  case "$arg" in
    --uninstall) UNINSTALL=1 ;;
    --no-restart) RESTART=0 ;;
    -h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $arg" >&2; exit 2 ;;
  esac
done

if [[ $UNINSTALL -eq 0 ]]; then
  command -v hyprctl >/dev/null || { echo "hyprctl not found: this is a Hyprland plugin." >&2; exit 1; }
  command -v jq >/dev/null || echo "warning: jq not found; the control script depends on it." >&2
  command -v omarchy >/dev/null || { echo "omarchy not found: install the Omarchy Shell first." >&2; exit 1; }
fi

if [[ $UNINSTALL -eq 1 ]]; then
  echo "→ disabling the bar widget"
  # disabling the plugin also takes it off the bar
  omarchy plugin disable "$PLUGIN_ID" >/dev/null 2>&1 || true

  echo "→ removing the plugin"
  rm -rf "$PLUGIN_DIR"
  omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true

  echo "→ removing the theme hook"
  rm -f "$HOOK_FILE"

  echo "→ removing the Hyprland rule"
  rm -f "$RULE_FILE"
  PLUGIN_LINES=(-e "$REQUIRE_LINE" -e "-- OpenBot Agent Dock: pinned to the right edge, above windows." -e "-- Dock de agentes do OpenBot: fixo na borda direita, acima das janelas.")
  # Touch hyprland.lua only when it has the plugin's lines. The new content is
  # written back into the same file (same inode), so its owner, mode and ACL stay
  # as they were; the temporary copy is private (mktemp creates it with mode 600).
  if [[ -f $HYPR_CONFIG ]] && grep -qF "${PLUGIN_LINES[@]}" "$HYPR_CONFIG"; then
    tmp=$(mktemp) || exit 1
    grep -vF "${PLUGIN_LINES[@]}" "$HYPR_CONFIG" > "$tmp"
    # do not leave trailing blank lines at the end of the file
    printf '%s\n' "$(cat "$tmp")" > "$HYPR_CONFIG"
    rm -f "$tmp"
    echo "  require removed from hyprland.lua"
  fi

  hyprctl reload >/dev/null 2>&1 || true
  echo "Removed."
  exit 0
fi

echo "→ installing the plugin in $PLUGIN_DIR"
mkdir -p "$PLUGIN_DIR"
for item in manifest.json Widget.qml openbot-dock-ctl.sh openbot-omarchy-palette.py i18n icons LICENSE NOTICE; do
  cp -a "$ROOT/$item" "$PLUGIN_DIR/"
done
chmod +x "$PLUGIN_DIR/openbot-dock-ctl.sh" "$PLUGIN_DIR/openbot-omarchy-palette.py"

echo "→ installing the theme hook in $HOOK_FILE"
mkdir -p "$(dirname "$HOOK_FILE")"
cp -a "$ROOT/hooks/theme-set.d/openbot-palette" "$HOOK_FILE"
chmod +x "$HOOK_FILE"
python3 -I "$PLUGIN_DIR/openbot-omarchy-palette.py" >/dev/null 2>&1 || echo "  warning: could not generate the Omarchy palette right now"

echo "→ installing the Hyprland rule in $RULE_FILE"
mkdir -p "$HYPR_DIR"
cp -a "$ROOT/hypr/openbot-dock.lua" "$RULE_FILE"

if [[ -f $HYPR_CONFIG ]] && ! grep -qF "$REQUIRE_LINE" "$HYPR_CONFIG"; then
  printf '\n-- OpenBot Agent Dock: pinned to the right edge, above windows.\n%s\n' "$REQUIRE_LINE" >> "$HYPR_CONFIG"
  echo "  require added to hyprland.lua"
else
  echo "  require already present in hyprland.lua"
fi

echo "→ enabling the bar widget"
# The running shell only knows plugins it has scanned: without a rescan, a plugin
# copied a moment ago is "not known" and cannot be enabled.
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
if ! omarchy plugin enable "$PLUGIN_ID" --section right --after omarchy.agents >/dev/null 2>&1 &&
   ! omarchy plugin enable "$PLUGIN_ID" --section right >/dev/null 2>&1; then
  echo "  warning: could not enable the widget; after the shell restarts, run:" >&2
  echo "    omarchy plugin enable $PLUGIN_ID --section right" >&2
fi

hyprctl reload >/dev/null 2>&1 || true

if [[ $RESTART -eq 1 ]]; then
  echo "→ restarting the shell"
  omarchy restart shell >/dev/null 2>&1 || true
fi

echo
echo "Done."
echo "  status: $PLUGIN_DIR/openbot-dock-ctl.sh status"
echo "  dock:   $PLUGIN_DIR/openbot-dock-ctl.sh dock-on"
echo
echo "Auto-hide for the dock is an OpenBot option (Settings → Agent Dock)."
