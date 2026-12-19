#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
  audio) cmd=pavucontrol; pkg=pavucontrol ;;
  bluetooth) cmd=blueman-manager; pkg=blueman ;;
  network) cmd=nm-connection-editor; pkg=network-manager-applet ;;
  appearance) cmd=nwg-look; pkg=nwg-look ;;
  displays) cmd=wdisplays; pkg=wdisplays ;;
  *) exit 2 ;;
esac
if ! command -v "$cmd" >/dev/null 2>&1; then
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -a 'HyprHub Settings' 'Tool is not installed' "Install with: sudo pacman -S $pkg"
  fi
  printf 'Missing %s (pacman: %s)\n' "$cmd" "$pkg" >&2
  exit 127
fi
exec "$cmd"
