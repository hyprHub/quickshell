#!/usr/bin/env python3
"""Staged per-user installation. No package installation or session restart."""
import argparse
from datetime import datetime
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

SOURCE = Path(__file__).resolve().parent.parent

def backup(path):
    stamp=datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    return path.with_name(path.name+'.hyprhub-backup-'+stamp)

def install(config, bins, shortcuts=True):
    target=config/'quickshell'
    if target.resolve() == SOURCE:
        raise RuntimeError('Run installer from the extracted release, not the installed directory')
    config.mkdir(parents=True, exist_ok=True)
    bins.mkdir(parents=True, exist_ok=True)
    staging=Path(tempfile.mkdtemp(prefix='.hyprhub-stage-', dir=config))
    saved=None
    wrapper=bins/'hyprhub-shell'
    old_wrapper=None
    activated=False
    launcher_touched=False
    try:
        shutil.copytree(SOURCE, staging, dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns('__pycache__','*.pyc'))
        # Preserve user-added font assets not shipped by this release.
        if target.is_dir() and not target.is_symlink():
            for relative in ('assets/fonts','gtavi/assets/fonts'):
                old=target/relative
                if old.is_dir():
                    for item in old.rglob('*'):
                        dest=staging/relative/item.relative_to(old)
                        if item.is_file() and not item.is_symlink() and not dest.exists():
                            dest.parent.mkdir(parents=True,exist_ok=True)
                            shutil.copy2(item,dest)
        if target.exists() or target.is_symlink():
            saved=backup(target)
            target.rename(saved)
        staging.rename(target)
        activated=True
        if wrapper.exists() or wrapper.is_symlink():
            old_wrapper=backup(wrapper)
            wrapper.rename(old_wrapper)
        launcher_touched=True
        shutil.copy2(target/'scripts/hyprhub-shell',wrapper)
        wrapper.chmod(0o755)
    except BaseException:
        if activated:
            if target.is_symlink(): target.unlink()
            elif target.exists(): shutil.rmtree(target)
        if saved is not None and (saved.exists() or saved.is_symlink()):
            saved.rename(target)
        if launcher_touched and (wrapper.exists() or wrapper.is_symlink()):
            wrapper.unlink()
        if old_wrapper is not None and (old_wrapper.exists() or old_wrapper.is_symlink()):
            old_wrapper.rename(wrapper)
        raise
    finally:
        if staging.exists(): shutil.rmtree(staging)
    print('Installed: '+str(target))
    if saved: print('Backup: '+str(saved))
    if old_wrapper: print('Launcher backup: '+str(old_wrapper))
    if shortcuts:
        result=subprocess.run([sys.executable,str(target/'scripts/hypr_integration.py'),'install'],check=False)
        if result.returncode: print('NOTE: Shell installed; shortcut integration skipped. See message above.')
    print('Start/restart: '+str(wrapper)+' restart')
    return target

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--check','--dry-run',action='store_true',dest='check')
    parser.add_argument('--skip-shortcuts',action='store_true')
    parser.add_argument('--desktop-look',action='store_true',help='Apply the backed-up per-user desktop font/icon profile')
    args=parser.parse_args()
    if args.check:
        return subprocess.run([sys.executable,str(SOURCE/'scripts/doctor.py')]).returncode
    if os.geteuid()==0:
        parser.error('Run as your desktop user, without sudo')
    config=Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))
    bins=Path.home()/'.local/bin'
    target=install(config,bins,not args.skip_shortcuts)
    if args.desktop_look:
        result=subprocess.run([sys.executable,str(target/'scripts/system_appearance.py'),'apply'],check=False)
        if result.returncode:
            print('Shell installed; desktop appearance was not fully applied. Existing config was restored. See message above.')
            return result.returncode
    return 0

if __name__=='__main__':
    try: sys.exit(main())
    except (OSError,RuntimeError) as exc:
        print('Install failed: '+str(exc),file=sys.stderr); sys.exit(1)
