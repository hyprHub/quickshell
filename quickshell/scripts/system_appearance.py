#!/usr/bin/env python3
"""Optional per-user desktop font/icon profile with exact configuration recovery.
No sudo, package installs, downloads, theme scripts, compositor or service restarts.
"""
import argparse
from datetime import datetime
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from desktop_tools import atomic_text

ROOT=Path(__file__).resolve().parent.parent
THEME='HyprHub-Modern'


def update_ini(text,section,updates):
    pending=dict(updates);out=[];inside=False;found=False
    for line in text.splitlines(keepends=True):
        match=re.match(r'^\s*\[([^]]+)\]',line)
        if match:
            if inside:
                out.extend(k+'='+v+'\n' for k,v in pending.items());pending.clear()
            inside=match[1]==section
            found=found or inside
        if inside:
            key=re.match(r'^\s*([^#;=]+?)\s*=',line)
            if key and key[1].strip() in updates:
                name=key[1].strip();out.append(name+'='+updates[name]+'\n');pending.pop(name,None);continue
        out.append(line if line.endswith('\n') else line+'\n')
    if inside:out.extend(k+'='+v+'\n' for k,v in pending.items());pending.clear()
    if not found:
        if out and not out[-1].endswith('\n'):out[-1]+='\n'
        out.append('\n['+section+']\n');out.extend(k+'='+v+'\n' for k,v in pending.items())
    return ''.join(out)


def config_targets(config):
    return [config/'gtk-3.0/settings.ini',config/'gtk-4.0/settings.ini',
            config/'qt5ct/qt5ct.conf',config/'qt6ct/qt6ct.conf',
            config/'fontconfig/conf.d/99-hyprhub-look.conf']


def plan(config,data):
    return {'ok':True,'theme':THEME,'ui_font':'HyprHub Sans','mono_font':'HyprHub Mono',
            'config_files':[str(x) for x in config_targets(config)],
            'font_directory':str(data/'fonts/HyprHub'),
            'icon_directory':str(data/'icons'/THEME)}


def snapshot(config,state):
    folder=state/'hyprhub/appearance'/datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    folder.mkdir(parents=True,mode=0o700)
    records=[]
    for index,path in enumerate(config_targets(config)):
        if path.is_symlink():raise ValueError('Refusing configuration symlink: '+str(path))
        saved=folder/(str(index)+'.original')
        existed=path.is_file()
        if existed:shutil.copy2(path,saved)
        records.append({'path':str(path),'existed':existed,'saved':saved.name})
    atomic_text(folder/'manifest.json',json.dumps({'schema':1,'files':records},indent=2))
    return folder


def restore(config,folder):
    folder=Path(folder)
    if folder.is_symlink():raise ValueError('Backup folder is a symlink')
    manifest=json.loads((folder/'manifest.json').read_text())
    allowed={str(p) for p in config_targets(config)}
    if manifest.get('schema')!=1 or {x['path'] for x in manifest.get('files',[])}!=allowed:
        raise ValueError('This backup does not belong to the current desktop profile')
    records=manifest['files']
    for record in records:
        target=Path(record['path']);saved=folder/record['saved']
        if target.is_symlink() or Path(record['saved']).name!=record['saved'] or saved.is_symlink():raise ValueError('Unsafe recovery path')
        if record['existed'] and not saved.is_file():raise ValueError('Incomplete recovery snapshot')
    for record in records:
        target=Path(record['path'])
        if record['existed']:atomic_text(target,(folder/record['saved']).read_text())
        else:target.unlink(missing_ok=True)
    return {'ok':True,'restored':str(folder)}


def apply(config,data,state,refresh=True):
    for path in config_targets(config):
        if path.is_symlink():raise ValueError('Refusing configuration symlink: '+str(path))
        if path.exists() and not path.is_file():raise ValueError('Not a config file: '+str(path))
    fonts=data/'fonts/HyprHub';icons=data/'icons'/THEME
    if fonts.is_symlink() or icons.is_symlink():raise ValueError('Resource directory is a symlink')
    backup=snapshot(config,state)
    try:
        fonts.mkdir(parents=True,exist_ok=True)
        for source in (ROOT/'assets/fonts').glob('HyprHub*.ttf'):shutil.copy2(source,fonts/source.name)
        for source in (ROOT/'assets/fonts').glob('*LICENSE*'):shutil.copy2(source,fonts/source.name)
        for source in (ROOT/'assets/fonts').glob('*OFL*'):shutil.copy2(source,fonts/source.name)
        shutil.copytree(ROOT/'desktop/icons'/THEME,icons,dirs_exist_ok=True)
        for path in config_targets(config)[:2]:
            old=path.read_text() if path.exists() else ''
            atomic_text(path,update_ini(old,'Settings',{'gtk-font-name':'HyprHub Sans 10','gtk-icon-theme-name':THEME}))
        for version in (5,6):
            path=config/f'qt{version}ct/qt{version}ct.conf';old=path.read_text() if path.exists() else ''
            weight=50 if version==5 else 400
            text=update_ini(old,'Appearance',{'icon_theme':THEME})
            text=update_ini(text,'Fonts',{
                'general':f'"HyprHub Sans,10,-1,5,{weight},0,0,0,0,0"',
                'fixed':f'"HyprHub Mono,10,-1,5,{weight},0,0,0,0,0"'})
            atomic_text(path,text)
        aliases=[('sans-serif','HyprHub Sans'),('system-ui','HyprHub Sans'),('monospace','HyprHub Mono'),('SF Pro Display','HyprHub Sans'),('SF Mono','HyprHub Mono')]
        xml='<?xml version="1.0"?>\n<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">\n<fontconfig>\n'+''.join('  <alias><family>'+name+'</family><prefer><family>'+family+'</family></prefer></alias>\n' for name,family in aliases)+'</fontconfig>\n'
        atomic_text(config_targets(config)[-1],xml)
        if refresh and shutil.which('fc-cache'):
            result=subprocess.run(['fc-cache','-f',str(fonts)],capture_output=True,text=True,timeout=30)
            if result.returncode:raise RuntimeError(result.stderr.strip() or 'Font cache refresh failed')
    except BaseException:
        restore(config,backup);raise
    return dict(plan(config,data),backup=str(backup),restart_apps=True)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('action',choices=['preview','apply','restore']);parser.add_argument('backup',nargs='?')
    args=parser.parse_args()
    config=Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))
    data=Path(os.environ.get('XDG_DATA_HOME',str(Path.home()/'.local/share')))
    state=Path(os.environ.get('XDG_STATE_HOME',str(Path.home()/'.local/state')))
    if args.action=='apply' and os.geteuid()==0:raise ValueError('Run as the desktop user, without sudo')
    result=plan(config,data) if args.action=='preview' else apply(config,data,state) if args.action=='apply' else restore(config,Path(args.backup))
    print(json.dumps(result,ensure_ascii=False,indent=2))

if __name__=='__main__':
    try:main()
    except (OSError,ValueError,RuntimeError,TypeError,subprocess.SubprocessError) as exc:
        print(json.dumps({'ok':False,'error':str(exc)}));sys.exit(1)
