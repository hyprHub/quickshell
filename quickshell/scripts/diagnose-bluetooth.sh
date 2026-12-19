#!/usr/bin/env bash
# Read-only checks; no privileged commands and no service restarts.
set -u
printf '\n=== Bluetooth controller ===\n'
if command -v bluetoothctl >/dev/null; then
  bluetoothctl show 2>&1 | grep -E 'Name:|Powered:|Discoverable:|Pairable:' || true
  bluetoothctl devices Connected 2>&1 || true
else echo 'bluetoothctl not installed'; fi
printf '\n=== Audio services ===\n'
for unit in pipewire.service pipewire-pulse.service wireplumber.service; do
  printf '%-24s ' "$unit"
  systemctl --user is-active "$unit" 2>/dev/null || true
done
printf '\n=== Pulse compatibility ===\n'
if command -v pactl >/dev/null 2>&1; then
  pactl info 2>&1 | grep -E 'Server Name|Default Sink|Default Source' || true
  printf '\n=== Output sinks ===\n'
  pactl list short sinks 2>&1 || true
  printf '\n=== Bluetooth cards and profiles ===\n'
  pactl list cards 2>/dev/null | grep -Ei 'Name: bluez|Active Profile:|a2dp' | head -45 || true
else echo 'pactl missing: sudo pacman -S libpulse pipewire-pulse'; fi
printf '\n=== WirePlumber routing ===\n'
if command -v wpctl >/dev/null 2>&1; then wpctl status 2>&1 | head -110; else echo 'wpctl not installed'; fi
printf '\nCAUTION: Device MAC addresses may appear above. Redact before sharing diagnostics.\n'
