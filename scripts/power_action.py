#!/usr/bin/env python3
"""Single, allowlisted HyprHub power entrypoint (no shell / no sudo).

This backend runs only following an explicit click in a power menu. A failed
operation returns a bounded, machine-readable error so Bye can be dismissed.
"""
import json
import shutil
import subprocess
import sys

OPERATIONS = {
    # Hyprland 0.55+ uses Lua dispatcher expressions, not 'dispatch exit'.
    'logout': ['hyprctl', 'dispatch', 'hl.dsp.exit()'],
    'reboot': ['systemctl', 'reboot'],
    'poweroff': ['systemctl', 'poweroff'],
}


def execute(action: str, run=subprocess.run, locate=shutil.which):
    if action not in OPERATIONS:
        raise ValueError('Unsupported power action')
    cmd = OPERATIONS[action]
    if not locate(cmd[0]):
        raise RuntimeError(f'{cmd[0]} is not installed')
    try:
        result = run(cmd, capture_output=True, text=True, timeout=8, check=False)
    except subprocess.TimeoutExpired:
        raise RuntimeError(f'{action}: command timed out') from None
    except OSError as exc:
        raise RuntimeError(f'{action}: {exc}') from exc
    if result.returncode != 0:
        error = (result.stderr or result.stdout or '').strip()
        raise RuntimeError(f'{action}: {error[:300] or "operation was rejected"}')
    return {'ok': True, 'action': action}


def main():
    try:
        if len(sys.argv) != 2:
            raise ValueError('Specify logout, reboot, or poweroff')
        result = execute(sys.argv[1])
        print(json.dumps(result), flush=True)
        return 0
    except (ValueError, RuntimeError) as exc:
        print(json.dumps({'ok': False, 'error': str(exc)}), flush=True)
        return 1


if __name__ == '__main__':
    sys.exit(main())
