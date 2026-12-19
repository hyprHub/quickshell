#!/usr/bin/env bash
# set-cursor.sh — unified cursor switcher delegating to Quickshell cursor_theme.py
# Usage: set-cursor.sh <theme> [size]
set -euo pipefail

THEME="${1:-}"
SIZE="${2:-24}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
PY_SCRIPT="$CONFIG_HOME/quickshell/scripts/cursor_theme.py"

if [[ -f "$PY_SCRIPT" ]]; then
  exec python3 "$PY_SCRIPT" apply "$THEME" "$SIZE"
fi

json_err() {
  python3 -c 'import json,sys; print(json.dumps({"ok":False,"error":sys.argv[1]}))' "$1" >&2
  exit 1
}

[[ -n "$THEME" ]] || json_err "missing theme"
[[ "$THEME" =~ ^[A-Za-z0-9._+-]{1,128}$ ]] || json_err "invalid theme name"
[[ "$SIZE" =~ ^[0-9]{1,3}$ ]] || json_err "size must be an integer between 16 and 64"
(( 10#$SIZE >= 16 && 10#$SIZE <= 64 )) || json_err "size must be between 16 and 64"
SIZE="$((10#$SIZE))"

HYPR_DIR="$CONFIG_HOME/hypr"
mkdir -p "$HYPR_DIR/hyprhub" "$HOME/.icons/default" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/default"

printf '%s\n' "-- Managed by HyprHub set-cursor.sh" \
  "hl.env(\"XCURSOR_THEME\", \"$THEME\")" \
  "hl.env(\"XCURSOR_SIZE\", \"$SIZE\")" \
  "hl.env(\"HYPRCURSOR_THEME\", \"$THEME\")" \
  "hl.env(\"HYPRCURSOR_SIZE\", \"$SIZE\")" > "$HYPR_DIR/hyprhub/cursor.lua"

printf '[Icon Theme]\n# Managed by HyprHub\nInherits=%s\n' "$THEME" > "$HOME/.icons/default/index.theme"
printf '[Icon Theme]\n# Managed by HyprHub\nInherits=%s\n' "$THEME" > "${XDG_DATA_HOME:-$HOME/.local/share}/icons/default/index.theme"

python3 -c 'import json,sys; from pathlib import Path; Path(sys.argv[1]).write_text(json.dumps({"theme":sys.argv[2],"size":int(sys.argv[3])}, indent=2)+"\n")' \
  "$HYPR_DIR/hyprhub-cursor.json" "$THEME" "$SIZE"

if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface cursor-theme "$THEME" || true
  gsettings set org.gnome.desktop.interface cursor-size "$SIZE" || true
fi
if command -v hyprctl >/dev/null 2>&1; then
  hyprctl setcursor "$THEME" "$SIZE" || true
fi
if command -v dbus-update-activation-environment >/dev/null 2>&1; then
  dbus-update-activation-environment --systemd \
    "XCURSOR_THEME=$THEME" "XCURSOR_SIZE=$SIZE" \
    "HYPRCURSOR_THEME=$THEME" "HYPRCURSOR_SIZE=$SIZE" >/dev/null 2>&1 || true
fi
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user set-environment \
    "XCURSOR_THEME=$THEME" "XCURSOR_SIZE=$SIZE" \
    "HYPRCURSOR_THEME=$THEME" "HYPRCURSOR_SIZE=$SIZE" >/dev/null 2>&1 || true
fi

python3 -c 'import json,sys; print(json.dumps({"ok":True,"theme":sys.argv[1],"size":int(sys.argv[2]),"restart_session":True}))' "$THEME" "$SIZE"
