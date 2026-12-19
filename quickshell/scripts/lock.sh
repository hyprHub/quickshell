#!/usr/bin/env bash
set -euo pipefail
if command -v hyprhub-lock >/dev/null 2>&1; then
    exec hyprhub-lock lock
fi
command -v hyprlock >/dev/null 2>&1 || { echo 'hyprlock is missing' >&2; exit 1; }
pgrep -xu "$(id -u)" hyprlock >/dev/null 2>&1 && exit 0
exec hyprlock
