#!/usr/bin/env python3
"""HyprHub Shell — autonomous hardware profile detector & Hyprland Lua generator.

Detects laptop vs desktop form factor, battery, backlight, and GPU vendor(s)
(Intel, AMD, NVIDIA/RTX, Hybrid) from sysfs (optional lspci names), then writes:
  - ~/.config/hyprhub/hardware.json
  - ~/.config/hypr/hyprhub/hardware.lua

Zero shell=True, atomic writes, symlink refusal, safe offline --sys-root testing.
Repository: https://github.com/hyprHub/quickshell.git
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

VENDOR_MAP = {
    "0x8086": "intel",
    "0x10de": "nvidia",
    "0x1002": "amd",
}


def xdg_config_home() -> Path:
    raw = os.environ.get("XDG_CONFIG_HOME", "").strip()
    return Path(raw).expanduser() if raw else (Path.home() / ".config")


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


def detect_gpus(sys_root: Path) -> tuple[list[str], list[str]]:
    vendors: set[str] = set()
    drm_dir = sys_root / "class" / "drm"
    if drm_dir.is_dir():
        for card in sorted(drm_dir.iterdir()):
            name = card.name
            if not (name.startswith("card") and name[4:].isdigit()):
                continue
            vfile = card / "device" / "vendor"
            if vfile.is_file():
                try:
                    vid = vfile.read_text(encoding="utf-8").strip().lower()
                    if vid in VENDOR_MAP:
                        vendors.add(VENDOR_MAP[vid])
                except OSError:
                    pass

    names: list[str] = []
    if sys_root == Path("/sys") and shutil.which("lspci"):
        try:
            r = subprocess.run(["lspci"], capture_output=True, text=True, timeout=4, check=False)
            if r.returncode == 0:
                for line in r.stdout.splitlines():
                    low = line.lower()
                    if any(k in low for k in ("vga compatible controller", "3d controller", "display controller")):
                        parts = line.split(":", 2)
                        desc = parts[-1].strip() if len(parts) >= 3 else line.strip()
                        if desc:
                            names.append(desc)
                            if not vendors:
                                if "nvidia" in low:
                                    vendors.add("nvidia")
                                if "intel" in low:
                                    vendors.add("intel")
                                if "amd" in low or "ati" in low or "radeon" in low:
                                    vendors.add("amd")
        except (OSError, subprocess.SubprocessError):
            pass

    return sorted(vendors), names


def classify_gpu_profile(vendors: list[str]) -> str:
    s = set(vendors)
    if "nvidia" in s and "intel" in s:
        return "hybrid-intel-nvidia"
    if "nvidia" in s and "amd" in s:
        return "hybrid-amd-nvidia"
    if s == {"nvidia"}:
        return "nvidia"
    if s == {"intel"}:
        return "intel"
    if s == {"amd"}:
        return "amd"
    if len(s) > 1:
        return "multi"
    return "generic"


def detect_profile(sys_root: Path = Path("/sys")) -> dict:
    ps_dir = sys_root / "class" / "power_supply"
    has_battery = False
    if ps_dir.is_dir():
        has_battery = any(p.name.startswith("BAT") for p in ps_dir.iterdir())

    bl_dir = sys_root / "class" / "backlight"
    has_backlight = False
    if bl_dir.is_dir():
        try:
            has_backlight = any(bl_dir.iterdir())
        except OSError:
            has_backlight = False

    vendors, gpu_names = detect_gpus(sys_root)
    gpu_profile = classify_gpu_profile(vendors)
    form_factor = "laptop" if (has_battery or has_backlight) else "desktop"

    return {
        "formFactor": form_factor,
        "hasBattery": has_battery,
        "hasBacklight": has_backlight,
        "gpuVendors": vendors,
        "gpuNames": gpu_names,
        "gpuProfile": gpu_profile,
    }


def render_hardware_lua(profile: dict) -> str:
    ff = profile["formFactor"]
    gp = profile["gpuProfile"]
    names = ", ".join(profile["gpuNames"]) if profile["gpuNames"] else gp

    lines = [
        "-- Managed by HyprHub hardware detector (scripts/hw_profile.py)",
        "-- Repository: https://github.com/hyprHub/quickshell.git",
        f"-- Form factor: {ff} | GPU profile: {gp}",
        f"-- Detected GPU(s): {names}",
        "",
    ]

    if gp == "nvidia":
        lines.extend([
            "-- Standalone NVIDIA / RTX GPU on Wayland",
            'hl.env("LIBVA_DRIVER_NAME", "nvidia")',
            'hl.env("GBM_BACKEND", "nvidia-drm")',
            'hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")',
            'hl.env("NVD_BACKEND", "direct")',
        ])
    elif gp == "intel":
        lines.extend([
            "-- Intel GPU (Mesa / iHD)",
            'hl.env("LIBVA_DRIVER_NAME", "iHD")',
        ])
    elif gp == "amd":
        lines.extend([
            "-- AMD / Radeon GPU (Mesa / radeonsi)",
            'hl.env("LIBVA_DRIVER_NAME", "radeonsi")',
        ])
    elif gp == "hybrid-intel-nvidia":
        lines.extend([
            "-- Hybrid Intel + NVIDIA: Intel iHD drives the desktop smoothly;",
            "-- run heavy apps on dGPU with: __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia <app>",
            'hl.env("LIBVA_DRIVER_NAME", "iHD")',
        ])
    elif gp == "hybrid-amd-nvidia":
        lines.extend([
            "-- Hybrid AMD + NVIDIA: AMD radeonsi drives the desktop smoothly;",
            "-- run heavy apps on dGPU with: __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia <app>",
            'hl.env("LIBVA_DRIVER_NAME", "radeonsi")',
        ])
    else:
        lines.append("-- Generic/virtual GPU: no vendor-specific LIBVA override applied")

    lines.append("")
    return "\n".join(lines)


def recommended_packages(profile: dict) -> list[str]:
    gp = profile["gpuProfile"]
    hints = []
    if gp in ("intel", "hybrid-intel-nvidia"):
        hints.append("intel-media-driver")
    if gp in ("amd", "hybrid-amd-nvidia"):
        hints.append("libva-mesa-driver")
    if gp in ("nvidia", "hybrid-intel-nvidia", "hybrid-amd-nvidia"):
        hints.extend(["nvidia-utils", "libva-nvidia-driver"])
    if profile["hasBacklight"]:
        hints.append("brightnessctl")
    return hints


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("action", choices=["detect", "apply"])
    ap.add_argument("--sys-root", default="/sys", help="Override /sys for offline testing")
    args = ap.parse_args()

    try:
        profile = detect_profile(Path(args.sys_root))
        hints = recommended_packages(profile)
        if args.action == "detect":
            print(json.dumps({"ok": True, "profile": profile, "recommended": hints}, ensure_ascii=False))
            return 0

        cfg_home = xdg_config_home()
        json_path = cfg_home / "hyprhub" / "hardware.json"
        lua_path = cfg_home / "hypr" / "hyprhub" / "hardware.lua"
        atomic_write(json_path, json.dumps(profile, ensure_ascii=False, indent=2) + "\n", mode=0o644)
        atomic_write(lua_path, render_hardware_lua(profile), mode=0o644)
        print(json.dumps({
            "ok": True,
            "profile": profile,
            "recommended": hints,
            "jsonPath": str(json_path),
            "luaPath": str(lua_path),
        }, ensure_ascii=False))
        return 0
    except (OSError, ValueError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False))
        return 1


if __name__ == "__main__":
    sys.exit(main())
