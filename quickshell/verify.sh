#!/usr/bin/env bash
set -Eeuo pipefail
export PYTHONDONTWRITEBYTECODE=1
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
bash "$HERE/test-static.sh"
python3 "$HERE/scripts/check_qml.py"
python3 "$HERE/scripts/check_qml_bindings.py"
python3 "$HERE/scripts/test_backends.py"
python3 "$HERE/scripts/test_settings.py"
python3 "$HERE/scripts/test_release.py"
python3 "$HERE/scripts/test_next_release.py"
python3 "$HERE/scripts/test_visual_system.py"
python3 "$HERE/scripts/test_privacy.py"
python3 "$HERE/scripts/test_security_v32.py"
if command -v node >/dev/null 2>&1; then
  node "$HERE/scripts/test_bar_state.js"
  node "$HERE/scripts/test_controls.js"
  node "$HERE/scripts/test_background.js"
  node "$HERE/scripts/test_sfx.js"
else
  printf 'NOTE: Node.js absent; optional bar JS roundtrip skipped.\n'
fi
if [[ ${RUN_QT_THEME_TESTS:-0} == 1 ]]; then
  python3 "$HERE/scripts/test_theme_runtime.py"
fi
printf '\nAll offline checks passed; graphical runtime still requires testing on your laptop.\n'
