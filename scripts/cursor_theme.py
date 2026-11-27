#!/usr/bin/env python3
"""Hyprland Lua (0.55+) and legacy conf cursor switching, with backups."""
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
def theme_roots():
    xdg = Path(os.environ.get('XDG_DATA_HOME', str(home()/'.local/share')))
    return [home()/'.icons', xdg/'icons', Path('/usr/local/share/icons'), Path('/usr/share/icons')]
def themes():
    names=set()
    for root in theme_roots():
        if root.is_dir():
            for child in root.iterdir():
                if child.is_dir() and ((child/'cursors').is_dir() or (child/'manifest.hl').is_file()):
                    names.add(child.name)
    return sorted(names,key=str.casefold)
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
    try: return json.loads(state_path().read_text())
    except (OSError, ValueError): return {}
def current_theme():
    saved=state()
    if saved.get('theme') in themes(): return saved['theme']
    if shutil.which('gsettings'):
        try:
            res = subprocess.run(['gsettings','get','org.gnome.desktop.interface','cursor-theme'],
                                 text=True, capture_output=True,timeout=3,check=True)
            return res.stdout.strip().strip("'\"")
        except (OSError, subprocess.SubprocessError): pass
    return os.environ.get('XCURSOR_THEME','default')
def atomic_write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_symlink(): raise RuntimeError('refusing to overwrite symlink: '+str(path))
    tmp=path.with_name(path.name+'.tmp')
    try:
        tmp.write_text(value,encoding='utf-8')
        tmp.replace(path)
    finally:
        if tmp.exists(): tmp.unlink()
def backup_append(main, marker, line):
    if main.is_symlink(): raise RuntimeError('main configuration is a symlink: '+str(main))
    old=main.read_text(encoding='utf-8')
    if marker in old: return False
    backup=main.with_name(main.name+'.before-hyprhub-cursor-'+datetime.now().strftime('%Y%m%d-%H%M%S'))
    shutil.copy2(main,backup)
    with main.open('a',encoding='utf-8') as fd:
        fd.write('\n'+ ('--' if main.suffix=='.lua' else '#')+' HyprHub cursor include\n'+line+'\n')
    return True

def apply(theme,size):
    if theme not in themes() or not re.fullmatch(r'[a-zA-Z0-9_.+\-]+',theme):
        raise ValueError('Cursor theme not installed or unsafe name: '+theme)
    if not 16<=size<=64: raise ValueError('Cursor size must be 16–64')
    hypr=config_home()/'hypr'
    lua=hypr/'hyprland.lua'; conf=hypr/'hyprland.conf'
    main=lua if lua.exists() or lua.is_symlink() else conf
    if not main.is_file(): raise RuntimeError('No Hyprland Lua or conf found')
    if main.is_symlink(): raise RuntimeError('Main Hyprland config is a symlink: unchanged for safety')
    dirs=[root/theme for root in theme_roots()]
    is_hyprcursor=any((d/'manifest.hl').is_file() for d in dirs)
    is_xcursor=any((d/'cursors').is_dir() for d in dirs)
    if not (is_hyprcursor or is_xcursor): raise RuntimeError('No cursor payload found')
    # Update the compositor immediately when a Hyprcursor theme is available.
    # XCursor-only themes cannot be set immediately using hyprctl setcursor.
    live=False
    if is_hyprcursor and shutil.which('hyprctl'):
        r=subprocess.run(['hyprctl','setcursor',theme,str(size)], capture_output=True,text=True,timeout=6)
        if r.returncode != 0:
            raise RuntimeError('hyprctl setcursor: '+(r.stderr.strip() or r.stdout.strip()))
        live=True
    if main.suffix=='.lua':
        module=hypr/'hyprhub'/'cursor.lua'
        content=(f'-- Managed by HyprHub Settings\n'
                 f'hl.env("XCURSOR_THEME", "{theme}")\n'
                 f'hl.env("XCURSOR_SIZE", "{size}")\n')
        if is_hyprcursor:
            content+=(f'hl.env("HYPRCURSOR_THEME", "{theme}")\n'
                      f'hl.env("HYPRCURSOR_SIZE", "{size}")\n')
        marker='require("hyprhub.cursor")'
    else:
        module=hypr/'hyprhub-cursor.conf'
        content=(f'# Managed by HyprHub Settings\n'
                 f'env = XCURSOR_THEME,{theme}\n'
                 f'env = XCURSOR_SIZE,{size}\n')
        if is_hyprcursor:
            content+=(f'env = HYPRCURSOR_THEME,{theme}\n'
                      f'env = HYPRCURSOR_SIZE,{size}\n')
        marker='source = ~/.config/hypr/hyprhub-cursor.conf'
    # Validate main path before changing managed modules.
    if main.is_symlink() or not os.access(main,os.W_OK):
        raise RuntimeError('Main config cannot be safely edited: '+str(main))
    atomic_write(module,content)
    backup_append(main,marker,marker)
    atomic_write(state_path(), json.dumps({'theme':theme,'size':size},ensure_ascii=False,indent=2)+'\n')
    gtk_ok=False
    if shutil.which('gsettings'):
        try:
            theme_ok=subprocess.run(['gsettings','set','org.gnome.desktop.interface','cursor-theme',theme],
                                     capture_output=True,text=True,timeout=5)
            size_ok=subprocess.run(['gsettings','set','org.gnome.desktop.interface','cursor-size',str(size)],
                                     capture_output=True,text=True,timeout=5)
            gtk_ok=(theme_ok.returncode==0 and size_ok.returncode==0)
        except (OSError,subprocess.SubprocessError): pass
    # Let DBus/systemd-launched *new* apps inherit the intended XCursor.
    # This does not change a running Hyprland cursor manager or old GTK apps.
    next_apps=False
    if shutil.which('dbus-update-activation-environment'):
        try:
            propagated=subprocess.run([
                'dbus-update-activation-environment', '--systemd',
                'XCURSOR_THEME='+theme, 'XCURSOR_SIZE='+str(size)],
                capture_output=True,text=True,timeout=5)
            next_apps=propagated.returncode==0
        except (OSError, subprocess.SubprocessError): pass
    print(json.dumps({'ok':True,'theme':theme,'size':size, 'format':main.suffix[1:],
                      'live':live,'restart_session':not live, 'gtk_updated':gtk_ok,
                      'next_apps_environment':next_apps}))

def main():
    ap=argparse.ArgumentParser()
    sub=ap.add_subparsers(dest='command',required=True)
    sub.add_parser('list'); do=sub.add_parser('apply')
    do.add_argument('theme');do.add_argument('size',type=int)
    a=ap.parse_args()
    try:
        if a.command=='list':
            print(json.dumps({'ok':True,'themes':themes(),'current':current_theme(),
                              'size':state().get('size',int(os.environ.get('XCURSOR_SIZE','24'))),
                              'formats':theme_formats()}))
        else: apply(a.theme,a.size)
        return 0
    except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as e:
        print(json.dumps({'ok':False,'error':str(e)}));return 1
if __name__=='__main__':sys.exit(main())
