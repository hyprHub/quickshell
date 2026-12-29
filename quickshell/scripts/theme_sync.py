#!/usr/bin/env python3
"""Safe, atomic, symlink-refusing theme switcher for HyprHub Native & Apple themes.

Applies matching palettes to Kitty, GTK 3/4 (Thunar), Rofi, btop, Fastfetch,
Qt6ct, and HyprHub custom SVG icon packs without sudo or destructive overwrites.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ALLOWED = {
    "native": {
        "dir": "hyprhub-native",
        "icon": "HyprHub-Native",
        "label": "HyprHub Native",
    },
    "apple": {
        "dir": "hyprhub-apple",
        "icon": "HyprHub-Apple",
        "label": "HyprHub Apple",
    },
}


def xdg_config() -> Path:
    val = os.environ.get("XDG_CONFIG_HOME", "").strip()
    return Path(val) if val else Path.home() / ".config"


def xdg_data() -> Path:
    val = os.environ.get("XDG_DATA_HOME", "").strip()
    return Path(val) if val else Path.home() / ".local/share"


def default_themes_root() -> Path:
    # Prefer installed themes dir, then adjacent repo root
    installed = xdg_data() / "hyprhub-themes"
    if (installed / "hyprhub-native").is_dir():
        return installed
    repo = Path(__file__).resolve().parents[2] / "themes"
    if (repo / "hyprhub-native").is_dir():
        return repo
    return installed


def atomic_write(dst: Path, content: str, backup: bool = True) -> bool:
    if dst.is_symlink():
        raise RuntimeError(f"Refusing to overwrite symlink: {dst}")
    dst.parent.mkdir(parents=True, exist_ok=True)
    if backup and dst.exists():
        bak = dst.with_name(dst.name + ".before-hyprhub-theme")
        if not bak.exists() and not bak.is_symlink():
            shutil.copy2(dst, bak)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{dst.name}.", dir=str(dst.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(content)
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(tmp_name, dst)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise
    return True


def ensure_kitty_include(kitty_conf: Path) -> bool:
    if kitty_conf.is_symlink():
        raise RuntimeError(f"Refusing to modify symlink: {kitty_conf}")
    line = "include hyprhub-theme.conf"
    if not kitty_conf.exists():
        atomic_write(kitty_conf, f"# HyprHub Kitty configuration\n{line}\n", backup=False)
        return True
    txt = kitty_conf.read_text(encoding="utf-8")
    if line in txt:
        return False
    new_txt = txt.rstrip() + f"\n\n# HyprHub dynamic theme\n{line}\n"
    atomic_write(kitty_conf, new_txt, backup=True)
    return True


def update_ini_icon(ini_path: Path, icon_name: str) -> bool:
    if ini_path.is_symlink():
        raise RuntimeError(f"Refusing to modify symlink: {ini_path}")
    if not ini_path.exists():
        content = f"[Settings]\ngtk-icon-theme-name={icon_name}\ngtk-application-prefer-dark-theme=1\n"
        return atomic_write(ini_path, content, backup=False)
    lines = ini_path.read_text(encoding="utf-8").splitlines()
    out: list[str] = []
    in_settings = False
    has_section = False
    replaced = False
    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            if in_settings and not replaced:
                out.append(f"gtk-icon-theme-name={icon_name}")
                replaced = True
            in_settings = s == "[Settings]"
            has_section = has_section or in_settings
            out.append(line)
            continue
        if in_settings and s.startswith("gtk-icon-theme-name="):
            out.append(f"gtk-icon-theme-name={icon_name}")
            replaced = True
        else:
            out.append(line)
    if in_settings and not replaced:
        out.append(f"gtk-icon-theme-name={icon_name}")
        replaced = True
    if not has_section:
        if out and out[-1] != "":
            out.append("")
        out.extend(["[Settings]", f"gtk-icon-theme-name={icon_name}", "gtk-application-prefer-dark-theme=1"])
    return atomic_write(ini_path, "\n".join(out) + "\n", backup=True)


def install_icons(themes_root: Path, icon_name: str) -> bool:
    src = themes_root / "icons" / icon_name
    if not src.is_dir():
        return False
    dst = xdg_data() / "icons" / icon_name
    if dst.is_symlink():
        raise RuntimeError(f"Refusing to overwrite icon symlink: {dst}")
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.exists():
        shutil.rmtree(dst)
    shutil.copytree(src, dst)
    if shutil.which("gtk-update-icon-cache"):
        subprocess.run(["gtk-update-icon-cache", "-q", "-f", str(dst)], check=False)
    return True


def apply_theme(mode: str, themes_root: Path | None = None, live: bool = True) -> dict:
    if mode not in ALLOWED:
        raise ValueError(f"Unsupported theme '{mode}'. Choose: {', '.join(ALLOWED)}")
    meta = ALLOWED[mode]
    troot = themes_root or default_themes_root()
    src_dir = troot / meta["dir"]
    if not src_dir.is_dir():
        raise FileNotFoundError(f"Theme directory not found: {src_dir}")

    cfg = xdg_config()
    mapping = [
        (src_dir / "kitty" / f"{meta['dir']}.conf", cfg / "kitty" / "hyprhub-theme.conf"),
        (src_dir / "gtk-3.0" / "gtk.css", cfg / "gtk-3.0" / "gtk.css"),
        (src_dir / "gtk-4.0" / "gtk.css", cfg / "gtk-4.0" / "gtk.css"),
        (src_dir / "rofi" / f"{meta['dir']}.rasi", cfg / "rofi" / "themes" / "hyprhub-theme.rasi"),
        (src_dir / "btop" / f"{meta['dir']}.theme", cfg / "btop" / "themes" / "hyprhub.theme"),
        (src_dir / "fastfetch" / "config.jsonc", cfg / "fastfetch" / "config.jsonc"),
        (src_dir / "fastfetch" / "logo.txt", cfg / "fastfetch" / "logo.txt"),
        (src_dir / "qt6ct" / f"{meta['dir']}.conf", cfg / "qt6ct" / "qt6ct.conf"),
    ]

    # Pre-flight symlink check before writing anything
    for _, dst in mapping:
        if dst.is_symlink():
            raise RuntimeError(f"Refusing to overwrite symlink: {dst}")
    kitty_conf = cfg / "kitty" / "kitty.conf"
    if kitty_conf.is_symlink():
        raise RuntimeError(f"Refusing to modify symlink: {kitty_conf}")

    updated: list[str] = []
    for src, dst in mapping:
        if not src.is_file():
            continue
        atomic_write(dst, src.read_text(encoding="utf-8"), backup=True)
        updated.append(str(dst))

    kitty_included = ensure_kitty_include(kitty_conf)
    icons_ok = install_icons(troot, meta["icon"])
    update_ini_icon(cfg / "gtk-3.0" / "settings.ini", meta["icon"])
    update_ini_icon(cfg / "gtk-4.0" / "settings.ini", meta["icon"])

    state_file = cfg / "hyprhub" / "theme.json"
    atomic_write(state_file, json.dumps({"mode": mode, "icon_theme": meta["icon"]}, indent=2) + "\n", backup=False)

    reloaded = []
    if live:
        if shutil.which("gsettings"):
            subprocess.run(
                ["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", meta["icon"]],
                check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
            subprocess.run(
                ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-dark"],
                check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            )
            reloaded.append("gsettings")
        if shutil.which("pkill"):
            r = subprocess.run(["pkill", "-SIGUSR1", "-x", "kitty"], check=False)
            if r.returncode == 0:
                reloaded.append("kitty")

    return {
        "ok": True,
        "mode": mode,
        "label": meta["label"],
        "icon_theme": meta["icon"],
        "icons_installed": icons_ok,
        "kitty_include_added": kitty_included,
        "updated_count": len(updated),
        "reloaded": reloaded,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="HyprHub unified theme switcher")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_apply = sub.add_parser("apply", help="Apply native or apple theme across apps")
    p_apply.add_argument("mode", choices=sorted(ALLOWED))
    p_apply.add_argument("--themes-root", type=Path, default=None)
    p_apply.add_argument("--no-live", action="store_true")

    sub.add_parser("status", help="Show current applied theme")

    args = parser.parse_args(argv)
    if args.cmd == "status":
        state_file = xdg_config() / "hyprhub" / "theme.json"
        if state_file.is_file():
            print(state_file.read_text(encoding="utf-8").strip())
        else:
            print(json.dumps({"mode": "unset"}))
        return 0

    try:
        res = apply_theme(args.mode, themes_root=args.themes_root, live=not args.no_live)
        print(json.dumps(res, indent=2))
        return 0
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
