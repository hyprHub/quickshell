#!/usr/bin/env python3
"""Restore an exact sibling shell backup; keep the current shell as another backup."""
import argparse
from datetime import datetime
import json
from pathlib import Path
import os
import subprocess
import sys


def backups(config):
    return [x for x in sorted(config.parent.glob(config.name+'.hyprhub-backup-*'),reverse=True)
            if not x.is_symlink() and x.is_dir() and (x/'shell.qml').is_file()]

def restore(config,chosen):
    config=Path(config).absolute();chosen=Path(chosen).absolute()
    if config.is_symlink() or chosen not in backups(config): raise ValueError('Select an existing backup for this shell')
    if not config.is_dir(): raise ValueError('Current shell is missing')
    saved=config.with_name(config.name+'.hyprhub-backup-'+datetime.now().strftime('%Y%m%d-%H%M%S-%f'))
    config.rename(saved)
    try:chosen.rename(config)
    except BaseException:
        saved.rename(config);raise
    return {'ok':True,'restored':str(chosen),'backup':str(saved)}

def main():
    parser=argparse.ArgumentParser();parser.add_argument('action',choices=['list','restore']);parser.add_argument('config');parser.add_argument('backup',nargs='?');parser.add_argument('--restart',action='store_true')
    args=parser.parse_args();config=Path(args.config)
    if args.action=='list': result={'ok':True,'backups':[{'path':str(x),'name':x.name} for x in backups(config)]}
    else:
        result=restore(config,Path(args.backup))
        if args.restart:
            wrapper=Path.home()/'.local/bin/hyprhub-shell'
            subprocess.Popen(['bash',str(wrapper),'restart'],stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True)
    print(json.dumps(result))

if __name__=='__main__':
    try:main()
    except (OSError,ValueError,TypeError) as exc:
        print(json.dumps({'ok':False,'error':str(exc)}));sys.exit(1)
