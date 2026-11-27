#!/usr/bin/env python3
"""Validated settings-only export/import with a recovery snapshot before writes."""
import argparse
from datetime import datetime
import json
import math
import os
from pathlib import Path
import re
import shutil
import sys
from urllib.parse import unquote,urlparse
from desktop_tools import atomic_text

FILES={'config.json','bar.json','island.json','desk.json'}
FORMAT='hyprhub-settings'
MAX_BYTES=4*1024*1024

def local_path(value):
    uri=urlparse(str(value))
    if uri.scheme:
        if uri.scheme!='file' or uri.netloc not in ('','localhost'): raise ValueError('Choose a local JSON file')
        return Path(unquote(uri.path))
    return Path(value).expanduser()

def validate_tree(value,depth=0):
    if depth>24: raise ValueError('Settings are nested too deeply')
    if isinstance(value,dict):
        if len(value)>5000: raise ValueError('Too many settings entries')
        for key,item in value.items():
            if not isinstance(key,str) or key in ('__proto__','prototype','constructor'): raise ValueError('Invalid settings key')
            validate_tree(item,depth+1)
    elif isinstance(value,list):
        if len(value)>5000: raise ValueError('Too many settings entries')
        for item in value: validate_tree(item,depth+1)
    elif type(value) in (int,float) and (abs(value)>1e12 or not math.isfinite(value)): raise ValueError('Number out of range')
    elif isinstance(value,str) and len(value)>4096: raise ValueError('Settings text is too long')
    elif value is not None and not isinstance(value,(str,int,float,bool)): raise ValueError('Invalid settings value')

def validate_config(data):
    source=(Path(__file__).parent.parent/'services/Prefs.qml').read_text()
    adapter=source[source.index('        JsonAdapter {'):]
    props=dict((name,kind) for kind,name in re.findall(r'property (bool|int|real|string|var) (\w+):',adapter))
    for key,value in data.items():
        if key not in props: raise ValueError('Unknown preference: '+key)
        kind=props[key]
        if kind=='bool' and type(value) is not bool: raise ValueError('Expected boolean: '+key)
        if kind=='string' and not isinstance(value,str): raise ValueError('Expected text: '+key)
        if kind in ('int','real') and (type(value) not in (int,float) or not math.isfinite(value) or (kind=='int' and value!=int(value))): raise ValueError('Expected number: '+key)
        ranges={'sfxVolume':(0,1),'timerVolume':(0,1),'uiScale':(.7,2.5),
                'weatherEveryMin':(15,180),'idleLockSec':(0,86400),'idleScreenOffSec':(0,86400),
                'idleDimLeadSec':(0,3600),'cornerRadius':(0,50),'timerRingSec':(0,86400),
                'timerTickSec':(0,3600),'timerSnoozeSec':(0,86400)}
        if key in ranges and not ranges[key][0]<=value<=ranges[key][1]: raise ValueError('Preference out of range: '+key)
        if kind=='string' and len(value)>256: raise ValueError('Preference text too long: '+key)
        if key=='monitorScales' and (not isinstance(value,dict) or any(type(v) not in (int,float) or not .7<=v<=2.5 for v in value.values())): raise ValueError('Invalid monitor scales')
        if key=='design' and value not in ('apple','native'): raise ValueError('Unknown theme')
        if key=='language' and value not in ('uz','en','ru'): raise ValueError('Unknown language')
        if key=='barPosition' and value not in ('top','bottom'): raise ValueError('Unknown bar position')
        if key=='osdStyle' and value!='island': raise ValueError('Unknown OSD style')

def validate(payload):
    if not isinstance(payload,dict) or payload.get('format')!=FORMAT or payload.get('version')!=1: raise ValueError('Not a HyprHub settings export')
    files=payload.get('files')
    if not isinstance(files,dict) or not files or set(files)-FILES: raise ValueError('Unexpected or empty settings files')
    validate_tree(files)
    for name,data in files.items():
        if not isinstance(data,dict): raise ValueError('Expected settings object: '+name)
        if name=='config.json': validate_config(data)
        allowed={'bar.json':{'cfgs','zones','style','nextKey','perScreen'},'island.json':{'style'},'desk.json':{'items','nextKey'}}.get(name)
        if allowed is not None and set(data)-allowed: raise ValueError('Unknown layout fields: '+name)
        expected={'bar.json':{'cfgs':dict,'zones':dict,'style':dict,'perScreen':bool},'island.json':{'style':dict},'desk.json':{'items':list}}.get(name,{})
        for key,kind in expected.items():
            if key in data and type(data[key]) is not kind: raise ValueError('Invalid layout field: '+name+'/'+key)
        if name=='desk.json' and any(not isinstance(item,dict) for item in data.get('items',[])): raise ValueError('Invalid widget entry')
    return files

def export_data(state):
    files={}
    for name in sorted(FILES):
        target=state/name
        if target.is_symlink(): raise ValueError('Settings symlink is not supported: '+name)
        if target.is_file():
            if target.stat().st_size>MAX_BYTES: raise ValueError('Settings file too large')
            files[name]=json.loads(target.read_text())
    data={'format':FORMAT,'version':1,'created_at':datetime.now().isoformat(),'files':files}
    validate(data)
    if len(json.dumps(data).encode())>MAX_BYTES: raise ValueError("Combined settings export is too large")
    return data

def snapshot(state):
    folder=state/'hyprhub-backups'/datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    folder.mkdir(parents=True,mode=0o700)
    # Recovery snapshots include exact current bytes, even if a malformed current file caused the import.
    for name in FILES:
        path=state/name
        if path.is_symlink(): raise ValueError('Refusing to replace settings symlink: '+name)
        if path.is_file(): shutil.copy2(path,folder/name)
    atomic_text(folder/'snapshot.json',json.dumps({'files':[n for n in sorted(FILES) if (folder/n).is_file()]}))
    return folder

def import_data(state,payload):
    files=validate(payload)
    state.mkdir(parents=True,exist_ok=True)
    if state.is_symlink(): raise ValueError('State directory is a symlink')
    for name in files:
        if (state/name).is_symlink(): raise ValueError('Refusing settings symlink')
    recovery=snapshot(state)
    written=[]
    try:
        for name,data in files.items():
            atomic_text(state/name,json.dumps(data,ensure_ascii=False,indent=2)+'\n'); written.append(name)
    except BaseException:
        for name in written:
            saved=recovery/name
            if saved.exists(): shutil.copy2(saved,state/name)
            else: (state/name).unlink(missing_ok=True)
        raise
    return {'ok':True,'files':list(files),'backup':str(recovery)}

def undo(state):
    folders=sorted((state/'hyprhub-backups').glob('*'),reverse=True)
    folders=[x for x in folders if x.is_dir() and not x.is_symlink() and (x/'snapshot.json').is_file()]
    if not folders: raise ValueError('No settings backup exists')
    previous=folders[0]
    names=json.loads((previous/'snapshot.json').read_text()).get('files')
    if not isinstance(names,list) or set(names)-FILES: raise ValueError('Invalid recovery snapshot')
    for name in names:
        if (previous/name).is_symlink(): raise ValueError('Snapshot symlink')
        json.loads((previous/name).read_text())
    for name in FILES:
        if (state/name).is_symlink(): raise ValueError('Settings symlink')
    recovery=snapshot(state)
    try:
        for name in FILES:
            if name in names: atomic_text(state/name,(previous/name).read_text())
            else: (state/name).unlink(missing_ok=True)
    except BaseException:
        for name in FILES:
            if (recovery/name).exists(): shutil.copy2(recovery/name,state/name)
            else: (state/name).unlink(missing_ok=True)
        raise
    return {'ok':True,'restored':str(previous),'backup':str(recovery)}

def main():
    parser=argparse.ArgumentParser();parser.add_argument('action',choices=['export','import','undo']);parser.add_argument('state');parser.add_argument('path',nargs='?')
    args=parser.parse_args();state=Path(args.state).expanduser()
    if args.action=='export':
        path=local_path(args.path); data=export_data(state); atomic_text(path,json.dumps(data,ensure_ascii=False,indent=2));path.chmod(0o600);result={'ok':True,'path':str(path)}
    elif args.action=='import':
        path=local_path(args.path)
        if path.stat().st_size>MAX_BYTES: raise ValueError('Export is too large')
        result=import_data(state,json.loads(path.read_text()))
    else: result=undo(state)
    print(json.dumps(result))

if __name__=='__main__':
    try:main()
    except (OSError,ValueError,TypeError) as exc:
        print(json.dumps({'ok':False,'error':str(exc)}));sys.exit(1)
