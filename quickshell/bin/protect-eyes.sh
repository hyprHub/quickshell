#!/usr/bin/env bash
# protect-eyes.sh — migrated into Quickshell native EyeCare service (services/EyeCare.qml)
set -euo pipefail
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
if command -v qs >/dev/null 2>&1 && [[ -f "$CONFIG/shell.qml" ]]; then
  exec qs ipc -p "$CONFIG" call eyecare status
fi
printf 'Eye Care is managed natively inside HyprHub Quickshell (Settings -> Ko‘z himoyasi).\n'
