#!/usr/bin/env bash
# set-cursor.sh – universal cursor switch for Hyprland (Lua config) + GTK + XWayland
# Usage: set-cursor.sh <theme> [size]

set -euo pipefail

THEME="${1:?missing theme}"
SIZE="${2:-24}"

# sanity check
if (( SIZE < 16 || SIZE > 64 )); then
  echo '{"ok":false,"error":"size must be between 16 and 64"}' >&2
  exit 1
fi

# ---- absolute paths ----
LUA_CONF="/home/grid/.config/hypr/hyprland.lua"
ICON_THEME="/home/grid/.icons/default/index.theme"

# ---- write env vars into the Lua config ----
# Remove any existing XCURSOR/HYPRCURSOR lines first
tmp=$(mktemp)
awk '!/hl\.env\("XCURSOR_/ && !/hl\.env\("HYPRCURSOR_/' "$LUA_CONF" > "$tmp"
cat >> "$tmp" <<EOF
hl.env("XCURSOR_THEME","$THEME")
hl.env("XCURSOR_SIZE","$SIZE")
hl.env("HYPRCURSOR_THEME","$THEME")
hl.env("HYPRCURSOR_SIZE","$SIZE")
EOF
mv "$tmp" "$LUA_CONF"

# ---- XWayland fallback ----
mkdir -p "$(dirname "$ICON_THEME")"
cat > "$ICON_THEME" <<EOF
[Icon Theme]
Inherits=$THEME
EOF

# ---- Persist state for HyprHub and prevent Matugen overwrite ----
STATE_JSON="/home/grid/.config/hypr/hyprhub-cursor.json"
mkdir -p "$(dirname "$STATE_JSON")"
cat > "$STATE_JSON" <<EOF
{
  "theme": "$THEME",
  "size": $SIZE
}
EOF

CURSOR_LUA="/home/grid/.config/hypr/hyprhub/cursor.lua"
mkdir -p "$(dirname "$CURSOR_LUA")"
cat > "$CURSOR_LUA" <<EOF
-- Managed by set-cursor.sh
hl.env("XCURSOR_THEME", "$THEME")
hl.env("XCURSOR_SIZE", "$SIZE")
hl.env("HYPRCURSOR_THEME", "$THEME")
hl.env("HYPRCURSOR_SIZE", "$SIZE")
EOF

# ---- GTK ini files ----
for v in gtk-3.0 gtk-4.0; do
  ini="$HOME/.config/$v/settings.ini"
  if [[ -f "$ini" ]]; then
    if grep -q "^gtk-cursor-theme-name=" "$ini"; then
      sed -i "s/^gtk-cursor-theme-name=.*/gtk-cursor-theme-name=$THEME/" "$ini"
    else
      echo "gtk-cursor-theme-name=$THEME" >> "$ini"
    fi
    if grep -q "^gtk-cursor-theme-size=" "$ini"; then
      sed -i "s/^gtk-cursor-theme-size=.*/gtk-cursor-theme-size=$SIZE/" "$ini"
    else
      echo "gtk-cursor-theme-size=$SIZE" >> "$ini"
    fi
  fi
done

# ---- GTK/Electron (gsettings) ----
if command -v gsettings >/dev/null; then
  gsettings set org.gnome.desktop.interface cursor-theme "$THEME" || true
  gsettings set org.gnome.desktop.interface cursor-size "$SIZE"   || true
fi

# ---- Hyprland live update (Hyprcursor payload only) ----
if command -v hyprctl >/dev/null; then
  hyprctl setcursor "$THEME" "$SIZE" || true
  hyprctl reload >/dev/null 2>&1 || true   # force re‑read of the Lua env vars
fi

# ---- DBus activation for newly‑started apps ----
if command -v dbus-update-activation-environment >/dev/null; then
  dbus-update-activation-environment --systemd \
    XCURSOR_THEME=$THEME XCURSOR_SIZE=$SIZE
fi

# ---- JSON result for Quickshell UI ----
cat <<EOS
{"ok":true,"theme":"$THEME","size":$SIZE,"restart_session":true}
EOS