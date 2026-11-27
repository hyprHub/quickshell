#!/usr/bin/env python3
"""Bundled desktop integrations. Subprocesses use argument arrays, never a shell."""
import argparse
from collections import Counter
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

IMAGES={'.jpg','.jpeg','.png','.webp','.bmp'}

def run(argv, timeout=12, binary=False):
    result=subprocess.run(argv,capture_output=True,text=not binary,timeout=timeout,check=False,
                          env=dict(os.environ,LC_ALL='C'))
    if result.returncode:
        error=result.stderr.decode(errors='replace') if binary else result.stderr
        raise RuntimeError(error.strip()[:400] or argv[0]+' failed')
    return result.stdout

def atomic_text(path,text):
    path=Path(path); path.parent.mkdir(parents=True,exist_ok=True)
    fd,name=tempfile.mkstemp(prefix='.'+path.name+'-',dir=path.parent)
    try:
        with os.fdopen(fd,'w') as stream: stream.write(text)
        os.replace(name,path)
    finally:
        if os.path.exists(name): os.unlink(name)

def wallpaper_list(directory):
    directory=Path(directory).expanduser()
    if not directory.is_dir(): return []
    return sorted(str(x.resolve()) for x in directory.iterdir() if x.is_file() and x.suffix.lower() in IMAGES and '\n' not in str(x))

def thumbnails(directory,destination):
    destination=Path(destination); destination.mkdir(parents=True,exist_ok=True)
    if not shutil.which('ffmpeg'): raise RuntimeError('ffmpeg is required for wallpaper thumbnails')
    colors=[]; failed=[]
    for source in wallpaper_list(directory):
        path=Path(source); target=destination/path.name
        try:
            if not target.is_file() or target.stat().st_mtime < path.stat().st_mtime:
                # Decode into a temporary filename; interrupted work never appears as a ready thumbnail.
                temporary=target.with_name('.'+target.stem+'-tmp'+target.suffix)
                try:
                    run(['ffmpeg','-nostdin','-v','error','-y','-i',str(path),'-vf',
                         'scale=600:400:force_original_aspect_ratio=increase,crop=600:400',
                         '-frames:v','1',str(temporary)],timeout=25)
                    temporary.replace(target)
                finally: temporary.unlink(missing_ok=True)
            pixel=run(['ffmpeg','-nostdin','-v','error','-i',str(target),'-vf','scale=1:1',
                       '-frames:v','1','-f','rawvideo','-pix_fmt','rgb24','pipe:1'],binary=True)
            if len(pixel)>=3 and '\t' not in path.name:
                colors.append(path.name+'\t#'+pixel[:3].hex())
        except (OSError,RuntimeError,subprocess.SubprocessError) as exc:
            failed.append({'name':path.name,'error':str(exc)})
    atomic_text(destination/'colors.tsv','\n'.join(colors)+'\n')
    return {'ok':not failed,'failed':failed,'indexed':len(colors)}

def wallpaper_set(path, reduced=False):
    path=Path(path).expanduser().resolve(strict=True)
    if path.suffix.lower() not in IMAGES: raise ValueError('Unsupported wallpaper format')
    if not shutil.which('swww'): raise RuntimeError('Install swww and start swww-daemon')
    cmd=['swww','img',str(path),'--transition-type','none' if reduced else 'fade']
    run(cmd,timeout=15)
    cfg=Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))
    atomic_text(cfg/'hypr/current-wallpaper',str(path)+'\n')
    return {'ok':True,'path':str(path)}

def history(path, wallpaper):
    path=Path(path); previous=path.read_text().splitlines() if path.is_file() else []
    atomic_text(path,'\n'.join((previous+[wallpaper])[-60:])+'\n')
    return {'ok':True}

def parse_outbound(text):
    result=[]; seen=set()
    for line in text.splitlines():
        parts=line.split()
        if len(parts)<5 or parts[0]!='ESTAB': continue
        peer=parts[4]
        host,_,port=peer.rpartition(':'); host=host.strip('[]')
        match=re.search(r'users:\(\("([^"\n]+)"',line)
        process=match.group(1) if match else '?'
        if not host or not port.isdigit(): continue
        row=(process,host,port)
        if row not in seen: result.append(row); seen.add(row)
    return result

def outbound():
    if not shutil.which('ss'): raise RuntimeError('ss (iproute2) is required')
    return '\n'.join('\t'.join(row) for row in parse_outbound(run(['ss','-Hntp'])))

def git_activity():
    configured=os.environ.get('HYPRHUB_GIT_ROOTS','')
    roots=[Path(x).expanduser() for x in configured.split(os.pathsep) if x] if configured else [Path.home()/x for x in ('Projects','Documents','dev')]
    repos=set()
    for root in roots:
        if (root/'.git').exists(): repos.add(root)
        if root.is_dir():
            for child in root.iterdir():
                if child.is_dir() and (child/'.git').exists(): repos.add(child)
    days=Counter()
    if not shutil.which('git'): raise RuntimeError('git is required')
    for repo in sorted(repos):
        try:
            for date in run(['git','-C',str(repo),'log','--since=1 year ago','--format=%ad','--date=short','--no-merges'],timeout=8).splitlines():
                if re.fullmatch(r'\d{4}-\d{2}-\d{2}',date): days[date]+=1
        except (OSError,RuntimeError,subprocess.SubprocessError): continue
    data={'days':dict(days),'repositories':len(repos)}
    atomic_text(Path.home()/'.cache/git-activity.json',json.dumps(data))
    return data

def clipboard(data, kind=''):
    digest=hashlib.sha256(data).hexdigest()[:16]
    if os.environ.get('CLIPBOARD_STATE')=='sensitive': return 'secret\t'+digest
    if data.startswith((b'\x89PNG',b'\xff\xd8',b'GIF8')):
        folder=Path(os.environ.get('XDG_RUNTIME_DIR',str(Path('/tmp')/('hyprhub-'+str(os.getuid())))))/'hyprhub'
        folder.mkdir(parents=True,exist_ok=True,mode=0o700)
        target=folder/'clipboard-image'
        fd=os.open(target,os.O_WRONLY|os.O_CREAT|os.O_TRUNC|os.O_NOFOLLOW,0o600)
        with os.fdopen(fd,'wb') as out: out.write(data)
        return 'img\t'+digest+'\t'+str(target)
    text=data.decode('utf-8',errors='replace')
    lines=text.splitlines()
    if lines and all(x.startswith('file://') for x in lines): return f'files\t{digest}\t{len(lines)}\tFiles'
    preview=' '.join(text.split())[:120]
    return 'txt\t'+digest+'\t'+preview

def failed_unlock():
    path=Path(os.environ.get('XDG_STATE_HOME',str(Path.home()/'.local/state')))/'hyprhub/failed-unlocks.log'
    old=path.read_text().splitlines() if path.is_file() else []
    atomic_text(path,'\n'.join((old+[datetime.now().isoformat()])[-100:])+'\n')
    return {'ok':True,'path':str(path)}

def main():
    parser=argparse.ArgumentParser(); parser.add_argument('action',choices=['wallpapers','thumbnails','wallpaper','history','outbound','git','clipboard','idle','failed-unlock']); parser.add_argument('args',nargs='*')
    args=parser.parse_args(); values=args.args
    if args.action=='wallpapers': print('\n'.join(wallpaper_list(values[0]))); return
    if args.action=='thumbnails': result=thumbnails(*values)
    elif args.action=='wallpaper': result=wallpaper_set(values[0],len(values)>1 and values[1]=='reduced')
    elif args.action=='history': result=history(*values)
    elif args.action=='outbound': print(outbound()); return
    elif args.action=='git': result=git_activity()
    elif args.action=='clipboard':
        data=sys.stdin.buffer.read(16*1024*1024+1)
        if len(data)>16*1024*1024: print('secret\toversize'); return
        print(clipboard(data)); return
    elif args.action=='failed-unlock': result=failed_unlock()
    elif args.action=='idle':
        if values[0]=='lock': run([str(Path(__file__).with_name('lock.sh'))])
        elif values[0] in ('dpms-on','dpms-off'): run(['hyprctl','dispatch','dpms',values[0].split('-')[1]])
        else: raise ValueError('Unknown idle action')
        result={'ok':True}
    print(json.dumps(result,ensure_ascii=False))

if __name__=='__main__':
    try: main()
    except (OSError,ValueError,IndexError,RuntimeError,subprocess.SubprocessError) as exc:
        print(json.dumps({'ok':False,'error':str(exc)}));sys.exit(1)
