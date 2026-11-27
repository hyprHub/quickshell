#!/usr/bin/env bash
set -euo pipefail
command -v hyprlock >/dev/null || { echo 'hyprlock is missing' >&2; exit 1; }
pgrep -xu "$(id -u)" hyprlock >/dev/null && exit 0
exec hyprlock
