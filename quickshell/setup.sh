#!/usr/bin/env bash
# One entry point: staged install + optional desktop fonts/icons + scoped restart.
set -Eeuo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
args=(); restart=1; check=0
for arg in "$@"; do
  case "$arg" in
    --no-restart) restart=0 ;;
    --check|--dry-run) check=1; args+=("--check") ;;
    --desktop-look|--skip-shortcuts|--force) args+=("$arg") ;;
    --help|-h) printf 'Usage: bash setup.sh [--desktop-look] [--no-restart] [--skip-shortcuts] [--force] [--check]\n'; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$arg" >&2; exit 2 ;;
  esac
done
python3 "$HERE/scripts/install.py" "${args[@]}"
if (( check )); then exit 0; fi
if (( restart )) && [[ -n ${WAYLAND_DISPLAY:-} ]] && { command -v quickshell >/dev/null || command -v qs >/dev/null; }; then
  "$HOME/.local/bin/hyprhub-shell" restart
else
  printf 'Start in your desktop session: ~/.local/bin/hyprhub-shell restart\n'
fi
printf 'Installed. Settings: ~/.local/bin/hyprhub-shell settings\n'
