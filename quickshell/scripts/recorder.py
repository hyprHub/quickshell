#!/usr/bin/env python3
"""Explicit, per-user wf-recorder start/stop. Never uses killall/pkill."""
import argparse
import fcntl
import json
import os
from pathlib import Path
import signal
import shutil
import subprocess
import sys
import time
from datetime import datetime
from desktop_tools import atomic_text


def folder():
    base=Path(os.environ.get('XDG_RUNTIME_DIR',str(Path('/tmp')/('hyprhub-'+str(os.getuid())))))
    if base.is_symlink(): raise RuntimeError('Runtime directory is a symlink')
    base.mkdir(parents=True,exist_ok=True,mode=0o700)
    root=base/'hyprhub-recording'
    if root.is_symlink(): raise RuntimeError('Recorder directory is a symlink')
    root.mkdir(mode=0o700,exist_ok=True)
    if root.stat().st_uid!=os.getuid(): raise RuntimeError('Recorder directory belongs to another user')
    root.chmod(0o700)
    return root


def proc_identity(pid, proc=Path('/proc')):
    try:
        stat=(proc/str(pid)/'stat').read_text().rsplit(')',1)[1].split()
        if stat[0]=='Z': return None
        command=(proc/str(pid)/'cmdline').read_bytes().split(b'\0')
        return {'ticks':stat[19],'argv':[v.decode(errors='replace') for v in command if v]}
    except (OSError,ValueError,IndexError): return None


def belongs(data, proc=Path('/proc')):
    try:
        identity=proc_identity(int(data['pid']),proc)
        return bool(identity and identity['ticks']==data['ticks']
                    and Path(identity['argv'][0]).name=='wf-recorder'
                    and data['file'] in identity['argv'])
    except (ValueError,KeyError,IndexError,TypeError): return False


def status(root):
    file=root/'session.json'
    try: data=json.loads(file.read_text())
    except (OSError,ValueError): return {'active':False}
    if belongs(data): return dict(data,active=True)
    file.unlink(missing_ok=True)
    (root/'recording.state').unlink(missing_ok=True)
    return {'active':False}


def system_audio_source():
    pactl = shutil.which('pactl')
    if not pactl:
        return ''
    try:
        sink = subprocess.run([pactl, 'get-default-sink'], capture_output=True, text=True, timeout=3, check=True).stdout.strip()
        if not sink:
            return ''
        cand = sink + '.monitor'
        srcs = subprocess.run([pactl, 'list', 'short', 'sources'], capture_output=True, text=True, timeout=3, check=False).stdout
        for line in srcs.splitlines():
            parts = line.split()
            if len(parts) >= 2 and parts[1] == cand:
                return cand
        return cand
    except (OSError, subprocess.SubprocessError):
        return ''


def worker(root, output, monitor='', audio=True):
    with (root/'lifetime.lock').open('a') as lock:
        try: fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
        except BlockingIOError: return 1
        executable=shutil.which('wf-recorder')
        if not executable: raise RuntimeError('wf-recorder is not installed')
        cmd=[executable,'-f',str(output)]
        if monitor: cmd+=['-o',monitor]
        if audio:
            src = system_audio_source()
            cmd += [f'--audio={src}'] if src else ['--audio']
        with (root/'recorder.log').open('w') as log:
            child=subprocess.Popen(cmd,stdin=subprocess.DEVNULL,stdout=log,stderr=log)
            identity=proc_identity(child.pid)
            for _ in range(10):
                if identity and identity['argv'] and Path(identity['argv'][0]).name=='wf-recorder': break
                if child.poll() is not None: raise RuntimeError('wf-recorder exited during startup')
                time.sleep(.03); identity=proc_identity(child.pid)
            if not identity: child.terminate(); raise RuntimeError('Cannot identify recorder process')
            data={'pid':child.pid,'ticks':identity['ticks'],'file':str(output),'monitor':monitor,'startedAt':int(time.time())}
            atomic_text(root/'session.json',json.dumps(data))
            atomic_text(root/'recording.state',f"{data['startedAt']}\t{monitor}\t{output}\n")
            try: return child.wait()
            finally:
                (root/'session.json').unlink(missing_ok=True)
                (root/'recording.state').unlink(missing_ok=True)


def execute(action,root,monitor='',audio=True):
    current=status(root)
    if action=='status': return dict(current,statePath=str(root/'recording.state'))
    if action=='toggle': action='stop' if current['active'] else 'start'
    if action=='stop':
        if not current['active']: return {'ok':True,'active':False}
        os.kill(int(current['pid']),signal.SIGINT)
        return {'ok':True,'stopping':True,'file':current['file']}
    if current['active']: return dict(current,ok=True)
    if not shutil.which('wf-recorder'): raise RuntimeError('wf-recorder is not installed')
    if not os.environ.get('WAYLAND_DISPLAY'): raise RuntimeError('A Wayland desktop session is required')
    destination=Path.home()/'Videos/Recordings'; destination.mkdir(parents=True,exist_ok=True)
    output=destination/('HyprHub-'+datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.mkv')
    args=[sys.executable,str(Path(__file__).resolve()),'_worker','--monitor',monitor,'--output',str(output)]
    if audio: args+=['--audio']
    with (root/'worker.log').open('w') as log:
        child=subprocess.Popen(args,stdin=subprocess.DEVNULL,stdout=log,stderr=log,start_new_session=True)
    for _ in range(40):
        current=status(root)
        if current['active']: return dict(current,ok=True)
        if child.poll() is not None: break
        time.sleep(.05)
    raise RuntimeError('Recorder did not start; '+(root/'worker.log').read_text()[-400:])


def main():
    parser=argparse.ArgumentParser();parser.add_argument('action',choices=['start','stop','toggle','status','_worker'])
    parser.add_argument('--monitor',default='');parser.add_argument('--output');parser.add_argument('--audio',action='store_true',default=True);parser.add_argument('--no-audio',action='store_true')
    args=parser.parse_args();root=folder()
    use_audio = args.audio and not args.no_audio
    if args.action=='_worker': return worker(root,Path(args.output),args.monitor,use_audio)
    with (root/'control.lock').open('a') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        print(json.dumps(execute(args.action,root,args.monitor,use_audio)))
    return 0

if __name__=='__main__':
    try: sys.exit(main())
    except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as exc:
        print(json.dumps({'ok':False,'error':str(exc)}));sys.exit(1)
