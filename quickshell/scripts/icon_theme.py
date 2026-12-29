#!/usr/bin/env python3
"""Safe, atomic, symlink-refusing global icon theme lister and switcher.

Updates GTK 3/4 settings.ini, Qt6ct (when present), and GNOME gsettings
without sudo or overwriting symlinks.
"""
from __future__ import annotations

import configparser
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def xdg_config() -> Path:
    val = os.environ.get("XDG_CONFIG_HOME", "").strip()
    return Path(val) if val else Path.home() / ".config"


def xdg_data() -> Path:
    val = os.environ.get("XDG_DATA_HOME", "").strip()
    return Path(val) if val else Path.home() / ".local/share"


def icon_search_dirs() -> list[Path]:
    return [
        xdg_data() / "icons",
        Path.home() / ".icons",
        Path("/usr/share/icons"),
    ]


def is_valid_icon_theme(theme_dir: Path) -> bool:
    idx = theme_dir / "index.theme"
    if not idx.is_file():
        return False
    name = theme_dir.name
    if name in ("default", "hicolor", "locolor"):
        return False
    try:
        text = idx.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        return False
    if "[Icon Theme]" not in text:
        return False
    # Exclude pure cursor-only themes (have cursors/ but no Directories= entry)
    has_dirs = any(line.strip().startswith("Directories=") for line in text.splitlines())
    return has_dirs


def list_themes() -> list[str]:
    found: set[str] = set()
    for base in icon_search_dirs():
        if not base.is_dir():
            continue
        try:
            for entry in base.iterdir():
                if entry.is_dir() and is_valid_icon_theme(entry):
                    found.add(entry.name)
        except OSError:
            continue
    # Put HyprHub themes first for quick discovery, then alphabetical
    return sorted(found, key=lambda n: (0 if n.startswith("HyprHub-") else 1, n.lower()))


def current_theme() -> str:
    gtk3 = xdg_config() / "gtk-3.0" / "settings.ini"
    if gtk3.is_file() and not gtk3.is_symlink():
        cp = configparser.RawConfigParser()
        cp.optionxform = str  # type: ignore[assignment]
        try:
            cp.read(gtk3, encoding="utf-8")
            val = cp.get("Settings", "gtk-icon-theme-name", fallback="").strip()
            if val:
                return val
        except configparser.Error:
            pass
    if shutil.which("gsettings"):
        r = subprocess.run(
            ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"],
            capture_output=True, text=True, check=False,
        )
        if r.returncode == 0:
            val = r.stdout.strip().strip("'\"")
            if val:
                return val
    return ""


def atomic_write(dst: Path, content: str) -> None:
    if dst.is_symlink():
        raise RuntimeError(f"Symlink ustiga yozilmaydi: {dst}")
    dst.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".hh-icon-", dir=str(dst.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(content)
        os.chmod(tmp_name, 0o644)
        os.replace(tmp_name, dst)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def update_gtk_settings(path: Path, theme: str) -> bool:
    if path.is_symlink():
        return False
    lines: list[str] = []
    if path.is_file():
        lines = path.read_text(encoding="utf-8", errors="ignore").splitlines()
    out: list[str] = []
    in_settings = False
    saw_settings = False
    updated = False
    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            if in_settings and not updated:
                out.append(f"gtk-icon-theme-name={theme}")
                updated = True
            in_settings = (s == "[Settings]")
            if in_settings:
                saw_settings = True
            out.append(line)
            continue
        if in_settings and s.startswith("gtk-icon-theme-name="):
            out.append(f"gtk-icon-theme-name={theme}")
            updated = True
        else:
            out.append(line)
    if not saw_settings:
        if out and out[-1] != "":
            out.append("")
        out.append("[Settings]")
        out.append(f"gtk-icon-theme-name={theme}")
    elif not updated:
        out.append(f"gtk-icon-theme-name={theme}")
    atomic_write(path, "\n".join(out) + "\n")
    return True


def update_qt6ct(theme: str) -> bool:
    path = xdg_config() / "qt6ct" / "qt6ct.conf"
    if not path.is_file() or path.is_symlink():
        return False
    lines = path.read_text(encoding="utf-8", errors="ignore").splitlines()
    out: list[str] = []
    in_app = False
    saw_app = False
    updated = False
    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            if in_app and not updated:
                out.append(f"icon_theme={theme}")
                updated = True
            in_app = (s == "[Appearance]")
            if in_app:
                saw_app = True
            out.append(line)
            continue
        if in_app and s.startswith("icon_theme="):
            out.append(f"icon_theme={theme}")
            updated = True
        else:
            out.append(line)
    if not saw_app:
        if out and out[-1] != "":
            out.append("")
        out.append("[Appearance]")
        out.append(f"icon_theme={theme}")
    elif not updated:
        out.append(f"icon_theme={theme}")
    atomic_write(path, "\n".join(out) + "\n")
    return True


def apply_theme(theme: str) -> dict:
    available = list_themes()
    if theme not in available:
        return {"ok": False, "error": f"Ikon mavzusi topilmadi: {theme}"}
    updated: list[str] = []
    for sub in ("gtk-3.0", "gtk-4.0"):
        p = xdg_config() / sub / "settings.ini"
        if update_gtk_settings(p, theme):
            updated.append(sub)
    if update_qt6ct(theme):
        updated.append("qt6ct")
    if shutil.which("gsettings"):
        r = subprocess.run(
            ["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", theme],
            capture_output=True, text=True, check=False,
        )
        if r.returncode == 0:
            updated.append("gsettings")
    return {"ok": True, "theme": theme, "updated": updated}


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[1] == "list":
        print(json.dumps({"ok": True, "themes": list_themes(), "current": current_theme()}))
        return 0
    if argv[1] == "apply":
        if len(argv) < 3 or not argv[2].strip():
            print(json.dumps({"ok": False, "error": "Ikon mavzusi nomi ko'rsatilmadi"}))
            return 2
        res = apply_theme(argv[2].strip())
        print(json.dumps(res))
        return 0 if res.get("ok") else 1
    print(json.dumps({"ok": False, "error": f"Noma'lum buyruq: {argv[1]}"}))
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
