<div align="center">

**English** | [O‘zbekcha](README.uz.md)

# HyprHub Shell

**A modular, hardware-aware Quickshell desktop for Arch Linux + Hyprland**

[![CI](https://github.com/hyprHub/quickshell/actions/workflows/ci.yml/badge.svg)](https://github.com/hyprHub/quickshell/actions/workflows/ci.yml)
![Version](https://img.shields.io/badge/version-4.1.30-7e9ec9)
![License](https://img.shields.io/badge/license-GPL--3.0-88b392)
![Platform](https://img.shields.io/badge/Arch_Linux-Hyprland-1793d1?logo=archlinux&logoColor=white)

[Screenshots](#screenshots) | [Features](#features) | [Installation](#installation) | [Keybindings](#keybindings) | [Rollback](#backup-and-rollback) | [Contributing](CONTRIBUTING.md)

</div>

---

## What's new in v4.1.30

- **Complete Uzbek / English localization:** Added `I18n.formatDate()` / `weekdayShort()` / `monthLong()` helpers and updated `DeskWeather`, `DeskClock`, `Modules`, `Greeting`, and `LockFace` so dates and weekdays switch cleanly with the selected language.
- **Localized weather conditions (`services/Weather.qml`):** Added `Weather.label` translating `wttr.in` conditions (such as `overcast` -> `to'liq bulutli`) in Uzbek mode.
- **Localized widget faces & System Center:** Added all 67 `face.*` keys (`full` -> `to'liq`, `compact` -> `ixcham`, etc.) in `FaceBadge.qml` and 16 `hub.*` keys in `HubPanel.qml` (`1 003` keys in both `lang/uz.json` and `lang/en.json`).

## Previous: v4.1.28

- **`services/Weather.qml`:** Fixed double `encodeURIComponent` in `wttr.in` URLs (so cities with spaces or apostrophes fetch properly) and removed duplicated `glyph` logic.
- **`desk/DeskFrame.qml`:** Added `fieldWidth`/`fieldHeight <= 0` guard on drag release to prevent persisting `NaN`/`Infinity` coordinates.
- **`bin/hyprhub-doctor`:** Updated the 4 legacy file paths to match the current layout (`hyprland.lua`, `hardware.lua`, `shell.qml`, `lang/uz.json`).

## Previous: v4.1.26

- **Distinct System Center vs. Quick Control (`HubPanel.qml`):** Removed Wi-Fi, Bluetooth, Audio output, Microphone, Screen recording, Volume/Brightness sliders, Search, and Battery from the left **System Center** panel so they stay exclusive to **Quick Control**. System Center now provides instant theme switching (`Dusk Slate` / `Matte Graphite`), quick Settings toggles (Night reading, Dock, Minimal mode, Bar position, Reduced motion, UI sounds), and one-tap jumps to every Settings tab alongside CPU/GPU/RAM, Monitor manager, and Power profile.

## Previous: v4.1.25

- **`install.sh` reliability fix:** Fixed step 2 (`install_deps`) so it runs during real installations instead of only dry-run mode.
- **Foreground `sudo -v` and error diagnostics:** Prompts for `sudo` before running backgrounded package installs and prints the last 20 new lines of `install.log` automatically if a command fails.
- **`hyprhub-doctor --fix`:** Detects conflicting notification daemons (`mako`, `dunst`, `swaync`), Qt/Quickshell version mismatches, unexpected symlinks, and `CHECKSUMS.sha256` integrity. `--fix` safely stops conflicting daemons only.
- **Cached GitHub Releases updater:** `scripts/update_check.py` checks `github.com/hyprHub/quickshell` releases via HTTPS with a 6-hour local cache, symlink guard, and `--force` flag.

## Screenshots

<div align="center">

<img src="assets/desktop.png" width="100%" alt="Desktop">

<img src="assets/island.gif" width="480" alt="Dynamic Island"><br><sub>Dynamic Island</sub>

</div>

<table>
<tr>
<td align="center" width="50%"><img src="assets/wifi.gif" width="100%" alt="Wi-Fi panel"><br><sub>Wi-Fi panel</sub></td>
<td align="center" width="50%"><img src="assets/audio.gif" width="100%" alt="Audio panel"><br><sub>Audio panel</sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="assets/power-menu.gif" width="100%" alt="Power menu"><br><sub>Power menu</sub></td>
<td align="center" width="50%"><img src="assets/settings.gif" width="100%" alt="Settings"><br><sub>Settings</sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="assets/quick-control.png" width="100%" alt="Quick control"><br><sub>Quick control</sub></td>
<td align="center" width="50%"><img src="assets/system-center.png" width="100%" alt="System center"><br><sub>System center</sub></td>
</tr>
</table>

## Features

| Module | Description |
|---|---|
| **Panels and Dynamic Island** | Left and right panels, central island, tray menus, notifications |
| **Hardware profile** | Auto-detects laptop or desktop, battery, backlight and GPU (Intel, AMD, NVIDIA, hybrid) |
| **Lock screen** | `hypridle` + `hyprlock`, appearance and timeouts configured in `Settings` |
| **Eye care** | Break timer and night reading mode |
| **Display and media** | Monitor manager, screenshots, system audio recording |
| **Themes** | Dusk Slate (`native`) and Matte Graphite (`apple`), custom icons and fonts |

## Installation

### 1. Packages

```bash
sudo pacman -S --needed hyprland hypridle hyprlock python rofi cliphist \
  wl-clipboard grim slurp libnotify pipewire wireplumber networkmanager \
  bluez bluez-utils qt6-5compat qt6-svg qt6-wayland qt6ct jq curl rsync \
  kitty thunar btop fastfetch wf-recorder
```

For Quickshell and night mode:

```bash
paru -S --needed quickshell hyprsunset
```

On laptops, also install `brightnessctl`.

### 2. HyprHub Shell

```bash
git clone https://github.com/hyprHub/quickshell.git
cd quickshell
bash install.sh --dry-run   # preview first
bash install.sh
hyprhub-shell restart
```

> [!IMPORTANT]
> The installer replaces `~/.config/quickshell` and `~/.config/hypr/hyprland.lua`. A full backup is made first, but you will need to re-apply your personal changes.

> [!NOTE]
> Make sure `~/.local/bin` is in your `PATH`.

### Installer options

| Option | Action |
|---|---|
| `--dry-run` | Shows the steps without changing anything |
| `--backup-only` | Creates a backup only |
| `--skip-deps` | Skips the package step |
| `--help` | Help |

Disable colors: `NO_COLOR=1 bash install.sh`

## Keybindings

| Keys | Action |
|---|---|
| `SUPER + Return` | Terminal (`kitty`) |
| `SUPER + R` | Launcher (fallback: Rofi) |
| `SUPER + Tab` | Overview |
| `SUPER + E` | File manager (`thunar`) |
| `SUPER + V` | Clipboard history |
| `SUPER + L` | Lock screen |
| `SUPER + Q` | Close window |
| `SUPER + W` | Fullscreen |
| `SUPER + P` | Toggle floating |
| `SUPER + J` | Toggle split |
| `SUPER + M` | Exit Hyprland |
| `SUPER + B` | Wallpaper (`waypaper`) |
| `SUPER + F` / `SUPER + T` | Firefox / Telegram |
| `ALT + C` | VS Code |
| `ALT + N` | Night reading mode |
| `ALT + S` or `Print` | Area screenshot |
| `SHIFT + Print` | Full-screen screenshot |
| `SUPER + Arrows` | Move focus |
| `SUPER + SHIFT + Arrows` | Move window |
| `SUPER + S` | Special workspace |

Screenshots are saved to `~/Pictures/Screenshots` and copied to the clipboard.

> `firefox`, `Telegram`, `code` and `waypaper` must be installed separately.

## Themes

```bash
hyprhub-theme apply native   # Dusk Slate
hyprhub-theme apply apple    # Matte Graphite
```

## Backup and rollback

Every install creates a backup in `~/.config/hyprhub-backups/backup-<YYYYMMDD-HHMMSS>/`:

```bash
bash ~/.config/hyprhub-backups/backup-<date>/restore.sh
hyprhub-shell restart
```

## Project structure

```text
.
├── .github/workflows/   # CI
├── hyprland/            # hyprland.lua, hypridle.conf, hyprlock.conf
├── quickshell/          # QML shell, scripts, bin, assets
├── rofi/                # Themes and clipboard-menu
├── themes/              # native, apple, icons
└── install.sh           # Backup and install
```

## Troubleshooting

| Problem | Solution |
|---|---|
| `hyprhub-shell: command not found` | Add `~/.local/bin` to your `PATH` |
| Shell does not start | Run `qs -p ~/.config/quickshell` to see the error |
| Installation error | Check `~/.local/state/hyprhub-shell/install.log` |
| System or notification conflicts | Run `hyprhub-doctor` (or `hyprhub-doctor --fix` to stop conflicting daemons) |

## Development

```bash
bash -n install.sh
find quickshell/scripts -name '*.py' -exec python3 -m py_compile {} +
(cd quickshell && sha256sum -c --quiet CHECKSUMS.sha256)
```

Guidelines: [CONTRIBUTING.md](CONTRIBUTING.md)

## License

[GPL-3.0](LICENSE). Third-party fonts (SIL OFL) and icons (ISC): [NOTICE.md](NOTICE.md)
