#!/usr/bin/env python3
"""HyprHub Shell — canonical hypridle/hyprlock configuration manager.

Single source of truth for ~/.config/hyprhub/lock-config.json,
~/.config/hypr/hypridle.conf, and ~/.config/hypr/hyprlock.conf.
Uses atomic writes, strict validation, symlink refusal, and argv-only subprocesses.
Repository: https://github.com/hyprHub/quickshell.git
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

DEFAULTS = {
    "idleEnabled": True,
    "lockMinutes": 5,
    "dpmsEnabled": True,
    "screenOffMinutes": 6,
    "dimEnabled": True,
    "dimLeadSec": 60,
    "lockBeforeSleep": True,
    "lockOnWake": True,
    "bgMode": "screenshot",       # screenshot | wallpaper | solid
    "blurPasses": 3,
    "blurSize": 6,
    "clockSize": 86,
    "showDate": True,
    "showUser": True,
    "showBattery": True,
    "showLayout": True,
    "animationsEnabled": True,
    "placeholder": "Parolni kiriting",
}

ALLOWED_BG_MODES = {"screenshot", "wallpaper", "solid"}
ALLOWED_PLACEHOLDERS = {
    "Parolni kiriting",
    "Kodingiz",
    "Qulf ochish",
}


def xdg_config_home() -> Path:
    raw = os.environ.get("XDG_CONFIG_HOME", "").strip()
    if raw:
        return Path(raw).expanduser()
    return Path.home() / ".config"


def paths():
    cfg = xdg_config_home()
    return {
        "json": cfg / "hyprhub" / "lock-config.json",
        "hypridle": cfg / "hypr" / "hypridle.conf",
        "hyprlock": cfg / "hypr" / "hyprlock.conf",
        "current_wall": cfg / "hypr" / "current-wallpaper",
    }


def _to_bool(val, fallback: bool) -> bool:
    if isinstance(val, bool):
        return val
    return fallback


def _to_int(val, fallback: int, lo: int, hi: int) -> int:
    try:
        num = int(round(float(val)))
    except (TypeError, ValueError):
        num = fallback
    return max(lo, min(hi, num))


def normalize(raw: dict | None) -> dict:
    src = raw if isinstance(raw, dict) else {}
    cfg = {
        "idleEnabled": _to_bool(src.get("idleEnabled"), DEFAULTS["idleEnabled"]),
        "lockMinutes": _to_int(src.get("lockMinutes"), DEFAULTS["lockMinutes"], 1, 120),
        "dpmsEnabled": _to_bool(src.get("dpmsEnabled"), DEFAULTS["dpmsEnabled"]),
        "screenOffMinutes": _to_int(src.get("screenOffMinutes"), DEFAULTS["screenOffMinutes"], 1, 180),
        "dimEnabled": _to_bool(src.get("dimEnabled"), DEFAULTS["dimEnabled"]),
        "dimLeadSec": _to_int(src.get("dimLeadSec"), DEFAULTS["dimLeadSec"], 10, 300),
        "lockBeforeSleep": _to_bool(src.get("lockBeforeSleep"), DEFAULTS["lockBeforeSleep"]),
        "lockOnWake": _to_bool(src.get("lockOnWake"), DEFAULTS["lockOnWake"]),
        "bgMode": src.get("bgMode", DEFAULTS["bgMode"]),
        "blurPasses": _to_int(src.get("blurPasses"), DEFAULTS["blurPasses"], 0, 5),
        "blurSize": _to_int(src.get("blurSize"), DEFAULTS["blurSize"], 2, 12),
        "clockSize": _to_int(src.get("clockSize"), DEFAULTS["clockSize"], 56, 112),
        "showDate": _to_bool(src.get("showDate"), DEFAULTS["showDate"]),
        "showUser": _to_bool(src.get("showUser"), DEFAULTS["showUser"]),
        "showBattery": _to_bool(src.get("showBattery"), DEFAULTS["showBattery"]),
        "showLayout": _to_bool(src.get("showLayout"), DEFAULTS["showLayout"]),
        "animationsEnabled": _to_bool(src.get("animationsEnabled"), DEFAULTS["animationsEnabled"]),
        "placeholder": src.get("placeholder", DEFAULTS["placeholder"]),
    }

    if cfg["bgMode"] not in ALLOWED_BG_MODES:
        cfg["bgMode"] = DEFAULTS["bgMode"]

    if not isinstance(cfg["placeholder"], str) or cfg["placeholder"].strip() == "":
        cfg["placeholder"] = DEFAULTS["placeholder"]
    else:
        clean = " ".join(cfg["placeholder"].replace("\n", " ").replace("#", "").replace("<", "").replace(">", "").split())[:32]
        cfg["placeholder"] = clean if clean in ALLOWED_PLACEHOLDERS else (clean or DEFAULTS["placeholder"])

    # Invariant: screen off must not fire before auto-lock when both are enabled
    if cfg["idleEnabled"] and cfg["dpmsEnabled"] and cfg["screenOffMinutes"] < cfg["lockMinutes"]:
        cfg["screenOffMinutes"] = cfg["lockMinutes"]

    # Invariant: dim timeout must remain strictly positive and before lock
    lock_sec = cfg["lockMinutes"] * 60
    if cfg["dimLeadSec"] >= lock_sec:
        cfg["dimLeadSec"] = max(10, lock_sec - 15) if lock_sec > 25 else 0

    return cfg


def load_config() -> dict:
    p = paths()["json"]
    if not p.is_file() or p.is_symlink():
        return dict(DEFAULTS)
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
        return normalize(data)
    except (OSError, json.JSONDecodeError):
        return dict(DEFAULTS)


def atomic_write(target: Path, content: str, mode: int = 0o644) -> None:
    if target.is_symlink():
        raise ValueError(f"Symlink rad etildi: {target}")
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}-", dir=target.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
        os.chmod(tmp_name, mode)
        os.replace(tmp_name, target)
    finally:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)


def render_hypridle(cfg: dict) -> str:
    lock_sec = cfg["lockMinutes"] * 60
    dpms_sec = cfg["screenOffMinutes"] * 60
    dim_sec = lock_sec - cfg["dimLeadSec"] if (cfg["dimEnabled"] and cfg["dimLeadSec"] > 0) else 0

    lines = [
        "# HyprHub Shell — hypridle configuration (generated by lock_config.py)",
        "# Repository: https://github.com/hyprHub/quickshell.git",
        "",
        "general {",
        "    lock_cmd = ~/.local/bin/hyprhub-lock lock",
    ]
    if cfg["lockBeforeSleep"]:
        lines.append("    before_sleep_cmd = loginctl lock-session")
    if cfg["lockOnWake"]:
        lines.append("    after_sleep_cmd = ~/.local/bin/hyprhub-lock wake")
    lines.extend([
        "    ignore_dbus_inhibit = false",
        "    ignore_systemd_inhibit = false",
        f"    inhibit_sleep = {3 if cfg['lockBeforeSleep'] else 0}",
        "}",
        "",
    ])

    if cfg["idleEnabled"]:
        if cfg["dimEnabled"] and dim_sec > 0:
            lines.extend([
                f"# Dim screen {cfg['dimLeadSec']}s before lock",
                "listener {",
                f"    timeout = {dim_sec}",
                "    on-timeout = command -v brightnessctl >/dev/null 2>&1 && brightnessctl -s set 20% || true",
                "    on-resume = command -v brightnessctl >/dev/null 2>&1 && brightnessctl -r || true",
                "}",
                "",
            ])

        lines.extend([
            f"# Auto-lock after {cfg['lockMinutes']} min inactivity",
            "listener {",
            f"    timeout = {lock_sec}",
            "    on-timeout = loginctl lock-session",
            "}",
            "",
        ])

        if cfg["dpmsEnabled"]:
            resume_cmd = "~/.local/bin/hyprhub-lock wake" if cfg["lockOnWake"] else "hyprctl dispatch dpms on"
            lines.extend([
                f"# Screen off after {cfg['screenOffMinutes']} min inactivity",
                "listener {",
                f"    timeout = {dpms_sec}",
                "    on-timeout = hyprctl dispatch dpms off",
                f"    on-resume = {resume_cmd}",
                "}",
                "",
            ])
    else:
        lines.append("# Avto-qulf o'chirilgan (Settings orqali istalgan payt yoqish mumkin)")
        lines.append("")

    return "\n".join(lines)


def _current_wallpaper_path() -> str:
    p = paths()["current_wall"]
    if p.is_file() and not p.is_symlink():
        try:
            text = p.read_text(encoding="utf-8").strip()
            if text and Path(text).is_file() and "\n" not in text:
                return text
        except OSError:
            pass
    return "screenshot"


def render_hyprlock(cfg: dict) -> str:
    bg_mode = cfg["bgMode"]
    if bg_mode == "solid":
        bg_path_line = "    # Solid HyprHub background"
    elif bg_mode == "wallpaper":
        bg_path_line = f"    path = {_current_wallpaper_path()}"
    else:
        bg_path_line = "    path = screenshot"

    blur_passes = 0 if bg_mode == "solid" else cfg["blurPasses"]
    clock_size = cfg["clockSize"]
    date_pos_y = 102 if clock_size <= 88 else 96

    lines = [
        "# HyprHub Shell — hyprlock configuration (generated by lock_config.py)",
        "# Repository: https://github.com/hyprHub/quickshell.git",
        "",
        "general {",
        "    hide_cursor = false",
        "    ignore_empty_input = true",
        "    immediate_render = true",
        "}",
        "",
        "animations {",
        f"    enabled = {'true' if cfg['animationsEnabled'] else 'false'}",
        "    bezier = glide, 0.19, 1.0, 0.22, 1.0",
        "    animation = fadeIn, 1, 3, glide",
        "    animation = fadeOut, 1, 2, glide",
        "    animation = inputFieldDots, 1, 2, glide",
        "}",
        "",
        "background {",
        "    monitor =",
        bg_path_line,
        "    color = rgba(12, 15, 22, 1.0)",
        f"    blur_passes = {blur_passes}",
        f"    blur_size = {cfg['blurSize']}",
        "    noise = 0.014",
        "    contrast = 0.92",
        "    brightness = 0.72",
        "    vibrancy = 0.12",
        "    vibrancy_darkness = 0.20",
        "}",
        "",
        "# Clock",
        "label {",
        "    monitor =",
        "    text = $TIME",
        "    color = rgba(215, 220, 245, 0.96)",
        f"    font_size = {clock_size}",
        "    font_family = HyprHub Mono",
        "    position = 0, 172",
        "    halign = center",
        "    valign = center",
        "    shadow_passes = 2",
        "    shadow_size = 4",
        "    shadow_color = rgba(0, 0, 0, 0.35)",
        "}",
        "",
    ]

    if cfg["showDate"]:
        lines.extend([
            "# Date (Uzbek)",
            "label {",
            "    monitor =",
            "    text = cmd[update:60000] ~/.local/bin/hyprhub-lock-status date",
            "    color = rgba(170, 178, 207, 0.90)",
            "    font_size = 16",
            "    font_family = HyprHub Sans",
            f"    position = 0, {date_pos_y}",
            "    halign = center",
            "    valign = center",
            "}",
            "",
        ])

    if cfg["showUser"]:
        lines.extend([
            "# Active user",
            "label {",
            "    monitor =",
            "    text = $USER",
            "    color = rgba(170, 178, 207, 0.86)",
            "    font_size = 14",
            "    font_family = HyprHub Sans",
            "    position = 0, -48",
            "    halign = center",
            "    valign = center",
            "}",
            "",
        ])

    placeholder = cfg["placeholder"]
    lines.extend([
        "# Password input field",
        "input-field {",
        "    monitor =",
        "    size = 286, 48",
        "    outline_thickness = 1",
        "    dots_size = 0.24",
        "    dots_spacing = 0.28",
        "    dots_center = true",
        "    dots_rounding = -1",
        "    outer_color = rgba(105, 114, 138, 0.48)",
        "    inner_color = rgba(24, 28, 39, 0.82)",
        "    font_color = rgba(215, 220, 245, 0.96)",
        "    check_color = rgba(145, 185, 248, 0.95)",
        "    fail_color = rgba(237, 145, 170, 0.95)",
        "    capslock_color = rgba(245, 194, 115, 0.92)",
        "    fade_on_empty = false",
        "    rounding = 14",
        "    font_family = HyprHub Sans",
        f'    placeholder_text = <span foreground="##aab2cf">{placeholder}</span>',
        '    fail_text = <span foreground="##ed91aa">Parol noto\'g\'ri ($ATTEMPTS)</span>',
        "    fail_transition = 200",
        "    position = 0, -98",
        "    halign = center",
        "    valign = center",
        "    shadow_passes = 2",
        "    shadow_size = 6",
        "    shadow_color = rgba(0, 0, 0, 0.30)",
        "}",
        "",
    ])

    if cfg["showLayout"]:
        lines.extend([
            "# Keyboard layout indicator",
            "label {",
            "    monitor =",
            "    text = $LAYOUT",
            "    color = rgba(170, 178, 207, 0.78)",
            "    font_size = 12",
            "    font_family = HyprHub Mono",
            "    position = -28, -24",
            "    halign = right",
            "    valign = top",
            "}",
            "",
        ])

    if cfg["showBattery"]:
        lines.extend([
            "# Battery readout",
            "label {",
            "    monitor =",
            "    text = cmd[update:15000] ~/.local/bin/hyprhub-lock-status battery",
            "    color = rgba(170, 178, 207, 0.78)",
            "    font_size = 12",
            "    font_family = HyprHub Sans",
            "    position = 0, 30",
            "    halign = center",
            "    valign = bottom",
            "}",
            "",
        ])

    return "\n".join(lines)


def restart_hypridle() -> bool:
    if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        return False
    if not shutil.which("hypridle"):
        return False
    uid = str(os.getuid())
    if shutil.which("pkill"):
        subprocess.run(["pkill", "-xu", uid, "hypridle"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        subprocess.Popen(
            ["hypridle"],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        return True
    except OSError:
        return False


def apply_config(cfg: dict, do_restart: bool = True) -> dict:
    norm = normalize(cfg)
    p = paths()
    atomic_write(p["json"], json.dumps(norm, ensure_ascii=False, indent=2) + "\n", mode=0o600)
    atomic_write(p["hypridle"], render_hypridle(norm), mode=0o644)
    atomic_write(p["hyprlock"], render_hyprlock(norm), mode=0o644)
    restarted = restart_hypridle() if do_restart else False
    return {
        "ok": True,
        "config": norm,
        "hypridleRestarted": restarted,
    }


def main() -> int:
    action = sys.argv[1] if len(sys.argv) > 1 else "get"
    no_restart = "--no-restart" in sys.argv[2:]
    try:
        if action == "get":
            print(json.dumps({"ok": True, "config": load_config()}, ensure_ascii=False))
            return 0
        if action == "render":
            res = apply_config(load_config(), do_restart=not no_restart)
            print(json.dumps(res, ensure_ascii=False))
            return 0
        if action == "reset":
            res = apply_config(DEFAULTS, do_restart=not no_restart)
            print(json.dumps(res, ensure_ascii=False))
            return 0
        if action in ("apply", "apply-json"):
            if action == "apply-json":
                raw = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2] != "--no-restart" else "{}"
            else:
                raw = sys.stdin.read()
            patch = json.loads(raw) if raw.strip() else {}
            if not isinstance(patch, dict):
                raise ValueError("Kutilgan JSON obyekt emas")
            merged = dict(load_config())
            merged.update(patch)
            res = apply_config(merged, do_restart=not no_restart)
            print(json.dumps(res, ensure_ascii=False))
            return 0
        raise ValueError(f"Noma'lum buyruq: {action}")
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False))
        return 1


if __name__ == "__main__":
    sys.exit(main())
