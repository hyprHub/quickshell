#!/usr/bin/env python3
"""Hyprland (Lua 0.55+ / legacy conf) + Quickshell/Qt5/Qt6 + GTK3/GTK4 + XWayland cursor switcher."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from datetime import datetime


def home(): return Path.home()
def config_home(): return Path(os.environ.get('XDG_CONFIG_HOME', str(home()/'.config')))
def data_home(): return Path(os.environ.get('XDG_DATA_HOME', str(home()/'.local/share')))
def theme_roots():
    return [home()/'.icons', data_home()/'icons', Path('/usr/local/share/icons'), Path('/usr/share/icons')]

def themes():
    names = set()
    for root in theme_roots():
        if root.is_dir():
            for child in root.iterdir():
                if child.is_dir() and ((child/'cursors').is_dir() or (child/'manifest.hl').is_file()):
                    names.add(child.name)
    return sorted(names, key=str.casefold)

def theme_formats():
    result = {}
    for name in themes():
        paths = [root/name for root in theme_roots()]
        result[name] = {
            'xcursor': any((path/'cursors').is_dir() for path in paths),
            'hyprcursor': any((path/'manifest.hl').is_file() for path in paths)
        }
    return result

def state_path(): return config_home()/'hypr'/'hyprhub-cursor.json'

def state():
    try: return json.loads(state_path().read_text(encoding='utf-8'))
    except (OSError, ValueError): return {}

def current_theme():
    saved = state()
    if saved.get('theme') in themes(): return saved['theme']
    if shutil.which('gsettings'):
        try:
            res = subprocess.run(['gsettings', 'get', 'org.gnome.desktop.interface', 'cursor-theme'],
                                 text=True, capture_output=True, timeout=3, check=True)
            val = res.stdout.strip().strip("'\"")
            if val: return val
        except (OSError, subprocess.SubprocessError): pass
    return os.environ.get('XCURSOR_THEME', 'default')

def atomic_write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_symlink(): raise RuntimeError('refusing to overwrite symlink: '+str(path))
    tmp = path.with_name(path.name+'.tmp')
    try:
        tmp.write_text(value, encoding='utf-8')
        tmp.replace(path)
    finally:
        if tmp.exists(): tmp.unlink()

def update_ini_section(path, section, kv_updates):
    """Safely update or create an INI file section with given key/value pairs."""
    if path.is_symlink():
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    lines = path.read_text(encoding='utf-8', errors='replace').splitlines() if path.is_file() else []
    target_hdr = f'[{section}]'
    out = []
    in_section = False
    section_found = False
    remaining = dict(kv_updates)

    for line in lines:
        stripped = line.strip()
        if stripped.startswith('[') and stripped.endswith(']'):
            if in_section and remaining:
                for k, v in remaining.items():
                    out.append(f'{k}={v}')
                remaining.clear()
            in_section = (stripped == target_hdr)
            if in_section:
                section_found = True
            out.append(line)
            continue
        if in_section and '=' in line and not stripped.startswith('#'):
            key = line.split('=', 1)[0].strip()
            if key in remaining:
                out.append(f'{key}={remaining.pop(key)}')
                continue
        out.append(line)

    if not section_found:
        if out and out[-1].strip() != '':
            out.append('')
        out.append(target_hdr)
    if remaining:
        for k, v in remaining.items():
            out.append(f'{k}={v}')

    atomic_write(path, '\n'.join(out) + '\n')
    return True

def update_xresources(theme, size):
    xr = home()/'.Xresources'
    if xr.is_symlink():
        return False
    lines = xr.read_text(encoding='utf-8', errors='replace').splitlines() if xr.is_file() else []
    out = []
    seen_theme = seen_size = False
    for line in lines:
        if re.match(r'^\s*Xcursor\.theme\s*:', line):
            out.append(f'Xcursor.theme: {theme}')
            seen_theme = True
        elif re.match(r'^\s*Xcursor\.size\s*:', line):
            out.append(f'Xcursor.size: {size}')
            seen_size = True
        else:
            out.append(line)
    if not seen_theme:
        out.append(f'Xcursor.theme: {theme}')
    if not seen_size:
        out.append(f'Xcursor.size: {size}')
    atomic_write(xr, '\n'.join(out) + '\n')
    if shutil.which('xrdb') and os.environ.get('DISPLAY'):
        try:
            subprocess.run(['xrdb', '-merge', str(xr)], capture_output=True, timeout=4, check=False)
        except (OSError, subprocess.SubprocessError): pass
    return True

def backup_append(main, marker, line):
    if main.is_symlink(): raise RuntimeError('main configuration is a symlink: '+str(main))
    old = main.read_text(encoding='utf-8')
    if marker in old: return False
    backup = main.with_name(main.name+'.before-hyprhub-cursor-'+datetime.now().strftime('%Y%m%d-%H%M%S'))
    shutil.copy2(main, backup)
    with main.open('a', encoding='utf-8') as fd:
        fd.write('\n'+('--' if main.suffix == '.lua' else '#')+' HyprHub cursor include\n'+line+'\n')
    return True

def apply(theme, size):
    if theme not in themes() or not re.fullmatch(r'[a-zA-Z0-9_.+\-]+', theme):
        raise ValueError('Cursor theme not installed or unsafe name: '+theme)
    if not 16 <= size <= 64: raise ValueError('Cursor size must be 16–64')
    hypr = config_home()/'hypr'
    lua = hypr/'hyprland.lua'; conf = hypr/'hyprland.conf'
    main = lua if lua.exists() or lua.is_symlink() else conf
    if not main.is_file(): raise RuntimeError('No Hyprland Lua or conf found')
    if main.is_symlink(): raise RuntimeError('Main Hyprland config is a symlink: unchanged for safety')
    dirs = [root/theme for root in theme_roots()]
    is_hyprcursor = any((d/'manifest.hl').is_file() for d in dirs)
    is_xcursor = any((d/'cursors').is_dir() for d in dirs)
    if not (is_hyprcursor or is_xcursor): raise RuntimeError('No cursor payload found')

    # 1. Try live Hyprland cursor update (works for Hyprcursor and newer XCursor-capable Hyprland).
    live = False
    hyprctl_error = ''
    if shutil.which('hyprctl'):
        try:
            r = subprocess.run(['hyprctl', 'setcursor', theme, str(size)], capture_output=True, text=True, timeout=6)
            if r.returncode == 0:
                live = True
            else:
                hyprctl_error = (r.stderr.strip() or r.stdout.strip())
        except (OSError, subprocess.SubprocessError) as e:
            hyprctl_error = str(e)

    # 2. Write managed Hyprland include. Only set HYPRCURSOR_THEME if manifest.hl exists;
    #    setting it for an XCursor-only theme causes Hyprland to fall back to the default cursor.
    if main.suffix == '.lua':
        module = hypr/'hyprhub'/'cursor.lua'
        lines = [
            '-- Managed by HyprHub Settings',
            f'hl.env("XCURSOR_THEME", "{theme}")',
            f'hl.env("XCURSOR_SIZE", "{size}")',
        ]
        if is_hyprcursor:
            lines.append(f'hl.env("HYPRCURSOR_THEME", "{theme}")')
            lines.append(f'hl.env("HYPRCURSOR_SIZE", "{size}")')
        content = '\n'.join(lines) + '\n'
        marker = 'require("hyprhub.cursor")'
    else:
        module = hypr/'hyprhub-cursor.conf'
        lines = [
            '# Managed by HyprHub Settings',
            f'env = XCURSOR_THEME,{theme}',
            f'env = XCURSOR_SIZE,{size}',
        ]
        if is_hyprcursor:
            lines.append(f'env = HYPRCURSOR_THEME,{theme}')
            lines.append(f'env = HYPRCURSOR_SIZE,{size}')
        content = '\n'.join(lines) + '\n'
        marker = 'source = ~/.config/hypr/hyprhub-cursor.conf'

    if main.is_symlink() or not os.access(main, os.W_OK):
        raise RuntimeError('Main config cannot be safely edited: '+str(main))
    atomic_write(module, content)
    backup_append(main, marker, marker)
    atomic_write(state_path(), json.dumps({'theme': theme, 'size': size}, ensure_ascii=False, indent=2)+'\n')

    # 3. XCursor / Qt5 / Qt6 / Wayland fallback index.theme in BOTH standard locations.
    icon_index = f'[Icon Theme]\n# Managed by HyprHub\nInherits={theme}\n'
    index_updated = []
    for idx_path in (home()/'.icons/default/index.theme', data_home()/'icons/default/index.theme'):
        if not idx_path.is_symlink():
            atomic_write(idx_path, icon_index)
            index_updated.append(str(idx_path))

    # 4. GTK 3 and GTK 4 settings.ini (creates file & [Settings] section if missing).
    gtk_ini_ok = True
    for ver in ('gtk-3.0', 'gtk-4.0'):
        ok = update_ini_section(
            config_home()/ver/'settings.ini',
            'Settings',
            {'gtk-cursor-theme-name': theme, 'gtk-cursor-theme-size': str(size)}
        )
        gtk_ini_ok = gtk_ini_ok and ok

    # 5. GNOME / GTK / Electron / browser gsettings.
    gtk_ok = False
    if shutil.which('gsettings'):
        try:
            theme_ok = subprocess.run(['gsettings', 'set', 'org.gnome.desktop.interface', 'cursor-theme', theme],
                                      capture_output=True, text=True, timeout=5)
            size_ok = subprocess.run(['gsettings', 'set', 'org.gnome.desktop.interface', 'cursor-size', str(size)],
                                     capture_output=True, text=True, timeout=5)
            gtk_ok = (theme_ok.returncode == 0 and size_ok.returncode == 0)
        except (OSError, subprocess.SubprocessError): pass

    # 6. XWayland / X11 fallback (.Xresources + xrdb).
    xr_ok = update_xresources(theme, size)

    # 7. Propagate cursor env vars to DBus and systemd user session (unset stale HYPRCURSOR_* for XCursor-only themes).
    next_apps = False
    env_vars = [f'XCURSOR_THEME={theme}', f'XCURSOR_SIZE={size}']
    if is_hyprcursor:
        env_vars.extend([f'HYPRCURSOR_THEME={theme}', f'HYPRCURSOR_SIZE={size}'])
    if shutil.which('dbus-update-activation-environment'):
        try:
            propagated = subprocess.run(
                ['dbus-update-activation-environment', '--systemd', *env_vars],
                capture_output=True, text=True, timeout=5)
            next_apps = (propagated.returncode == 0)
        except (OSError, subprocess.SubprocessError): pass
    if shutil.which('systemctl'):
        try:
            subprocess.run(
                ['systemctl', '--user', 'set-environment', *env_vars],
                capture_output=True, text=True, timeout=5, check=False)
            if not is_hyprcursor:
                subprocess.run(
                    ['systemctl', '--user', 'unset-environment', 'HYPRCURSOR_THEME', 'HYPRCURSOR_SIZE'],
                    capture_output=True, text=True, timeout=5, check=False)
        except (OSError, subprocess.SubprocessError): pass

    print(json.dumps({
        'ok': True,
        'theme': theme,
        'size': size,
        'format': main.suffix[1:],
        'live': live,
        'restart_session': not live,
        'gtk_updated': gtk_ok and gtk_ini_ok,
        'gtk_ini_updated': gtk_ini_ok,
        'index_updated': index_updated,
        'xresources_updated': xr_ok,
        'next_apps_environment': next_apps,
        'hyprctl_note': hyprctl_error
    }))

def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest='command', required=True)
    sub.add_parser('list')
    do = sub.add_parser('apply')
    do.add_argument('theme'); do.add_argument('size', type=int)
    a = ap.parse_args()
    try:
        if a.command == 'list':
            print(json.dumps({'ok': True, 'themes': themes(), 'current': current_theme(),
                              'size': state().get('size', int(os.environ.get('XCURSOR_SIZE', '24'))),
                              'formats': theme_formats()}))
        else:
            apply(a.theme, a.size)
        return 0
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as e:
        print(json.dumps({'ok': False, 'error': str(e)}))
        return 1

if __name__ == '__main__':
    sys.exit(main())
