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

# ---------------------------------------------------------------------------
# Pre-flight: detect existing bar / shell solutions on this machine
# ---------------------------------------------------------------------------
KNOWN_BARS = [
    ("waybar",         "Waybar",          "waybar"),
    ("eww",            "EWW (Elkowar's Wacky Widgets)", "eww"),
    ("ags",            "AGS (Aylur's GTK Shell)",       "ags"),
    ("astal",          "Astal",           "astal"),
    ("hyprpanel",      "HyprPanel",       "hyprpanel"),
    ("ironbar",        "Ironbar",         "ironbar"),
    ("polybar",        "polybar",         "polybar"),
    ("lemonbar",       "Lemonbar",        None),
    ("i3bar",          "i3bar",           None),
]

def detect_bars(config: Path):
    """Return list of (display_name, config_path_or_None) for detected bars."""
    found = []
    for binary, label, cfg_rel in KNOWN_BARS:
        has_bin = shutil.which(binary) is not None
        has_cfg = cfg_rel and (config / cfg_rel).exists()
        if has_bin or has_cfg:
            cfg_path = str(config / cfg_rel) if has_cfg else None
            found.append((label, cfg_path))
    return found

def preflight_check(config: Path, force: bool = False) -> bool:
    """
    Warn if another bar/shell is already present.
    Returns True  → safe to continue.
    Returns False → user aborted.
    """
    if force:
        return True

    # Is quickshell already installed?
    qs_exists = (config / "quickshell" / "shell.qml").exists()

    # Is quickshell actually running?
    try:
        out = subprocess.check_output(
            ["pgrep", "-x", "quickshell"], stderr=subprocess.DEVNULL
        )
        qs_running = bool(out.strip())
    except (subprocess.CalledProcessError, FileNotFoundError):
        qs_running = False

    bars = detect_bars(config)

    # If QS is already installed/running, no conflict — just update
    if qs_exists or qs_running:
        if bars:
            print("NOTE: Other bar(s) also detected alongside existing Quickshell —")
            for name, path in bars:
                print(f"  • {name}" + (f"  [{path}]" if path else ""))
            print("  Their configs are untouched; only ~/.config/quickshell is updated.")
        return True

    if not bars:
        return True  # Clean system — no conflicts

    # New install on a machine that already has a bar
    print()
    print("┌─────────────────────────────────────────────────────────┐")
    print("│  ⚠  Another shell/bar solution detected on this system  │")
    print("└─────────────────────────────────────────────────────────┘")
    print()
    for name, path in bars:
        print(f"  • {name}" + (f"\n      config: {path}" if path else ""))
    print()
    print("HyprHub Quickshell will be installed to ~/.config/quickshell/")
    print("and its launcher to ~/.local/bin/hyprhub-shell.")
    print()
    print("Your existing bar configs will NOT be deleted or modified.")
    print("You can run both side-by-side, or switch manually.")
    print()

    if not sys.stdin.isatty():
        print("Non-interactive mode: use --force to skip this check.")
        return False

    try:
        answer = input("Continue installation? [y/N] ").strip().lower()
    except (EOFError, KeyboardInterrupt):
        print()
        return False

    if answer not in ("y", "yes"):
        print("Installation cancelled. Run with --force to skip this check.")
        return False

    return True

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
    parser.add_argument('--force',action='store_true',help='Skip the existing-bar pre-flight check')
    args=parser.parse_args()
    if args.check:
        return subprocess.run([sys.executable,str(SOURCE/'scripts/doctor.py')]).returncode
    if os.geteuid()==0:
        parser.error('Run as your desktop user, without sudo')
    config=Path(os.environ.get('XDG_CONFIG_HOME',str(Path.home()/'.config')))
    bins=Path.home()/'.local/bin'
    if not preflight_check(config, force=args.force):
        return 1
    target=install(config,bins,not args.skip_shortcuts)
    # Install bin/ scripts to ~/.local/bin/ with backup and symlink safety
    bin_src = target / 'bin'
    if bin_src.is_dir():
        installed_bins = []
        for script in sorted(bin_src.iterdir()):
            if script.is_file() and not script.is_symlink():
                dest = bins / script.name
                if dest.is_symlink():
                    print(f'NOTE: Skipped symlink destination: {dest}')
                    continue
                if dest.exists():
                    shutil.copy2(dest, backup(dest))
                shutil.copy2(script, dest)
                dest.chmod(0o755)
                installed_bins.append(dest.name)
        if installed_bins:
            print(f'Scripts installed ({len(installed_bins)}): {bins}/')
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
