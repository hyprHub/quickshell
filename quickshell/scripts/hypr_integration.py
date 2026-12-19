#!/usr/bin/env python3
"""Install HyprHub shortcuts without overwriting existing Hyprland config/binds.

Hyprland >= 0.55 Lua uses hl.bind(keys, hl.dsp.global(...)); old configs use
`bind = ..., global, ...`. The installer never installs a bind found live in
`hyprctl binds -j` or matching an existing config declaration.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
from pathlib import Path
from datetime import datetime

# Key, QML GlobalShortcut name, description. Guide.qml uses these chords.
SHORTCUTS = [
    ("SUPER + TAB", "overview", "Overview"),
    ("SUPER + A", "audioPanel", "Audio"),
    ("SUPER + SHIFT + W", "deskEdit", "Desktop widgets"),
    ("SUPER + SHIFT + G", "guide", "HyprHub guide"),
    ("SUPER + SHIFT + A", "island", "Island options"),
    ("SUPER + SHIFT + N", "timer", "Timer"),
    ("SUPER + CTRL + N", "dnd", "Do not disturb"),
    ("SUPER + SHIFT + I", "settings", "HyprHub settings"),
    ("SUPER + SHIFT + B", "barBuilder", "Bar layout"),
    ("SUPER + SHIFT + L", "island", "Island customizer"),
]
# Exact key modifiers in Hyprland bind JSON; Hyprland uses X11 modmask bits.
MASKS = {"SHIFT": 1, "CTRL": 4, "ALT": 8, "SUPER": 64}

def hypr_home():
    return Path(os.environ.get('XDG_CONFIG_HOME', str(Path.home() / '.config'))) / 'hypr'

def canonical(chord):
    parts = [v.strip().upper() for v in chord.split('+')]
    return frozenset(parts[:-1]), parts[-1]

def active_binds():
    if not shutil.which('hyprctl'):
        return None
    expected = {canonical(chord): f'quickshell:{name}' for chord,name,_ in SHORTCUTS}
    try:
        r = subprocess.run(['hyprctl', 'binds', '-j'], capture_output=True,
                           text=True, timeout=5)
        if r.returncode: return None
        entries = json.loads(r.stdout)
        used = set()
        for ent in entries:
            key = str(ent.get('key', '')).upper()
            if not key: continue
            mask = int(ent.get('modmask', 0))
            mods = frozenset(k for k, bit in MASKS.items() if mask & bit)
            if not (str(ent.get('dispatcher','')).lower() == 'global'
                    and str(ent.get('arg','')) == expected.get((mods, key))):
                used.add((mods, key))
        return used
    except (OSError, subprocess.SubprocessError, ValueError, TypeError):
        return None

def source_binds(hypr):
    """Conservatively match explicit hl.bind and old bind = declarations."""
    used = set()
    for f in hypr.rglob('*') if hypr.is_dir() else []:
        if f.suffix not in {'.lua', '.conf'} or not f.is_file() or f.is_symlink():
            continue
        if f in {hypr / 'hyprhub' / 'shortcuts.lua', hypr / 'hyprhub-shortcuts.conf'}:
            continue
        try: content = f.read_text(encoding='utf-8')
        except (OSError, UnicodeError): continue
        for c in re.findall(r'\bhl\.bind\s*\(\s*["\']([^"\']+)["\']', content):
            try: used.add(canonical(c))
            except (ValueError, IndexError): pass
        for m in re.finditer(r'^\s*bind\w*\s*=\s*([^,]+),\s*([^,]+),', content, re.M):
            mods, key = m.groups()
            ms = frozenset(v for v in MASKS if v in mods.upper().replace('_', '+').replace(' ', '+').split('+'))
            used.add((ms, key.strip().upper()))
    return used

def backup_append(path, line, marker):
    if path.is_symlink():
        raise RuntimeError('refusing to edit symlink: ' + str(path))
    if not path.is_file():
        raise RuntimeError('main config is missing: ' + str(path))
    original = path.read_text(encoding='utf-8')
    if marker in original: return False
    backup = path.with_name(path.name + '.before-hyprhub-' + datetime.now().strftime('%Y%m%d-%H%M%S'))
    shutil.copy2(path, backup)
    with path.open('a', encoding='utf-8') as fd:
        fd.write('\n-- HyprHub shortcuts (managed include)\n' + line + '\n' if path.suffix == '.lua'
                 else '\n# HyprHub shortcuts (managed include)\n' + line + '\n')
    return True

def install(hypr=None, live=None):
    hypr = Path(hypr) if hypr else hypr_home()
    lua = hypr / 'hyprland.lua'
    conf = hypr / 'hyprland.conf'
    if lua.is_file() or lua.is_symlink():
        kind, main = 'lua', lua
    elif conf.is_file() or conf.is_symlink():
        kind, main = 'conf', conf
    else:
        raise RuntimeError('No hyprland.lua or hyprland.conf: shortcuts not installed')
    if main.is_symlink():
        raise RuntimeError('Hyprland config is a symlink. Skipping integration to avoid changing another file.')
    used = source_binds(hypr)
    if live is None: live = active_binds()
    if live is not None: used.update(live)
    accepted = [(chord,name,desc) for chord,name,desc in SHORTCUTS if canonical(chord) not in used]
    skipped = [(chord,name) for chord,name,_ in SHORTCUTS if canonical(chord) in used]
    if kind == 'lua':
        out = hypr / 'hyprhub' / 'shortcuts.lua'
        out.parent.mkdir(parents=True, exist_ok=True)
        content = '-- Managed by HyprHub. Existing user bindings take priority.\n' + '\n'.join(
            f'hl.bind("{chord}", hl.dsp.global("quickshell:{name}"), '
            + '{ description = "HyprHub: ' + desc + '" })'
            for chord, name, desc in accepted) + '\n'
        marker='require("hyprhub.shortcuts")'
        line=marker
    else:
        out = hypr / 'hyprhub-shortcuts.conf'
        content = '# Managed by HyprHub. Existing user bindings take priority.\n' + '\n'.join(
            f'bind = {"_".join(chord.split(" + ")[:-1])}, {chord.split(" + ")[-1]}, global, quickshell:{name}'
            for chord, name, _ in accepted) + '\n'
        marker='source = ~/.config/hypr/hyprhub-shortcuts.conf'
        line=marker
    # Write the managed module atomically, but never follow an untrusted symlink.
    if out.is_symlink(): raise RuntimeError('refusing to overwrite symlink: ' + str(out))
    tmp = out.with_name(out.name + '.tmp')
    tmp.write_text(content, encoding='utf-8')
    tmp.replace(out)
    changed = backup_append(main, line, marker)
    reloaded = False
    if shutil.which('hyprctl') and os.environ.get('HYPRLAND_INSTANCE_SIGNATURE'):
        try:
            rr = subprocess.run(['hyprctl', 'reload'], capture_output=True, text=True, timeout=5)
            reloaded = (rr.returncode == 0)
        except (OSError, subprocess.SubprocessError):
            pass
    return {'ok': True, 'format': kind, 'module': str(out), 'main_updated': changed, 'reloaded': reloaded,
            'installed': [name for _,name,_ in accepted], 'skipped': skipped,
            'live_binds_checked': live is not None}

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('command', choices=['install', 'list'])
    args=parser.parse_args()
    try:
        if args.command=='install': result=install()
        else: result={'ok': True, 'shortcuts': SHORTCUTS}
        print(json.dumps(result, ensure_ascii=False))
        return 0
    except (RuntimeError, OSError, UnicodeError) as e:
        print(json.dumps({'ok': False, 'error': str(e)}))
        return 1
if __name__ == '__main__':
    raise SystemExit(main())
