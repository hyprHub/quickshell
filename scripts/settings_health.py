#!/usr/bin/env python3
"""Read-only diagnostics for the unified Settings panel.
No actions, no configuration writes, no privileged commands.
"""
import json
from pathlib import Path
import os
import shutil
import subprocess
import sys

try:
    from hypr_integration import SHORTCUTS, canonical, MASKS
except ImportError:
    from scripts.hypr_integration import SHORTCUTS, canonical, MASKS

TOOLS = {
    'quickshell': 'quickshell', 'Hyprland': 'hyprctl',
    'audio': 'pactl', 'WirePlumber': 'wpctl', 'brightness': 'brightnessctl',
    'Bluetooth': 'bluetoothctl', 'Blueman': 'blueman-manager',
    'sound settings': 'pavucontrol', 'network settings': 'nm-connection-editor',
    'GTK appearance': 'nwg-look', 'display settings': 'wdisplays',
}


def get_bindings(run=subprocess.run):
    try:
        response = run(['hyprctl', 'binds', '-j'], text=True, capture_output=True, timeout=5)
        if response.returncode:
            return None
        values = json.loads(response.stdout)
        return values if isinstance(values, list) else None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def evaluate_shortcuts(binds):
    if binds is None:
        return {'status': 'unknown', 'active': 0, 'total': len(SHORTCUTS), 'conflicts': [], 'unbound': []}
    actual = {}
    for entry in binds:
        try:
            modmask = int(entry.get('modmask', 0))
            mods = frozenset(k for k, bit in MASKS.items() if modmask & bit)
            key = str(entry.get('key', '')).upper().strip()
            if not key:
                continue
            actual.setdefault((mods, key), set()).add((str(entry.get('dispatcher','')).lower(), str(entry.get('arg',''))))
        except (ValueError, TypeError, AttributeError):
            continue
    active = 0
    conflicts = []
    unbound = []
    for chord, name, desc in SHORTCUTS:
        entries = actual.get(canonical(chord), set())
        target = ('global', 'quickshell:' + name)
        if target in entries:
            active += 1
        elif entries:
            conflicts.append(chord + ' — ' + desc)
        else:
            unbound.append(chord + ' — ' + desc)
    return {'status': 'ok', 'active': active, 'total': len(SHORTCUTS),
            'conflicts': conflicts, 'unbound': unbound}


def report(find=shutil.which, run=subprocess.run):
    missing = [label for label, executable in TOOLS.items() if not find(executable)]
    if find('hyprctl'):
        bindings = get_bindings(run)
    else:
        bindings = None
    hypridle_running = False
    if find('pgrep'):
        try:
            res = run(['pgrep', '-x', 'hypridle'], text=True, capture_output=True, timeout=3)
            hypridle_running = res.returncode == 0
        except (OSError, subprocess.SubprocessError):
            pass
    return {'ok': True, 'missing': missing,
            'shortcuts': evaluate_shortcuts(bindings),
            'hypridle_running': hypridle_running}


def main():
    try:
        print(json.dumps(report(), ensure_ascii=False))
        return 0
    except Exception as error:
        # Do not hang a Settings window even with malformed runtime data.
        print(json.dumps({'ok': False, 'error': str(error)}))
        return 1


if __name__ == '__main__':
    sys.exit(main())
