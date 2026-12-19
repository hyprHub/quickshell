#!/usr/bin/env python3
"""Bounded, read-only desktop checks. Does not change audio, displays or power."""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import shutil
import subprocess


def probe(argv, run=subprocess.run, find=shutil.which):
    if not find(argv[0]): return {'status':'missing','command':argv[0]}
    try:
        result=run(argv,text=True,capture_output=True,timeout=6,check=False)
        output=(result.stdout or result.stderr or '').strip()[:6000]
        output=output.replace(str(Path.home()),'~')
        return {'status':'ok' if result.returncode==0 else 'error','code':result.returncode,'output':output}
    except (OSError,subprocess.SubprocessError) as exc:
        return {'status':'error','output':str(exc)[:300]}


def collect(config, run=subprocess.run, find=shutil.which):
    qs=find('quickshell') or find('qs')
    commands={'hyprland_version':['hyprctl','version'], 'config_errors':['hyprctl','configerrors'],
              'pipewire':['wpctl','get-volume','@DEFAULT_AUDIO_SINK@'],
              'backlight':['brightnessctl','--class=backlight','--machine-readable'],
              'networkmanager':['nmcli','general','status']}
    if qs:
        commands.update({'quickshell_version':[qs,'--version'],
                         'instances':[qs,'list','-p',str(config)],
                         'background_apps':[qs,'ipc','-p',str(config),'call','backgroundApps','count']})
    checks={key:probe(argv,run,find) for key,argv in commands.items()}
    if not qs: checks['quickshell_version']={'status':'missing','command':'quickshell/qs'}
    errors=checks.get('config_errors',{})
    if errors.get('status')=='ok' and errors.get('output','').strip() not in ('','ok','[]'):
        errors['status']='error'
    return {'schema':1,'created_at':datetime.now(timezone.utc).isoformat(),
            'wayland':bool(os.environ.get('WAYLAND_DISPLAY')),'checks':checks,
            'limitations':'Read-only probe; opening panels, rendering, pairing and hardware writes are not tested.'}


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--config',default=str(Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))/'quickshell'))
    parser.add_argument('--json',action='store_true'); parser.add_argument('--save',action='store_true')
    args=parser.parse_args(); data=collect(Path(args.config))
    if args.save:
        folder=Path(os.environ.get('XDG_STATE_HOME',str(Path.home()/'.local/state')))/'hyprhub/diagnostics'
        folder.mkdir(parents=True,exist_ok=True,mode=0o700)
        output=folder/('runtime-'+datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.json')
        output.write_text(json.dumps(data,ensure_ascii=False,indent=2)); output.chmod(0o600)
        print(json.dumps({'ok':True,'path':str(output),'checks':data['checks']}))
    elif args.json: print(json.dumps(data,ensure_ascii=False,indent=2))
    else:
        for name,status in data['checks'].items(): print(f"{name}: {status['status']}")
        print(data['limitations'])

if __name__=='__main__': main()
