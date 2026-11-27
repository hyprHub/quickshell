#!/usr/bin/env bash
set -euo pipefail
[[ ${1:-} =~ ^[0-9]{1,3}$ ]] && (( 10#$1 <= 100 )) || exit 2
exec wpctl set-volume @DEFAULT_AUDIO_SOURCE@ "$1%"
