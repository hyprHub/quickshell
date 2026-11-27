# HyprHub Shell 3.1.2

A unified UI layer for Quickshell / Hyprland: Apple/native themes, left/right panels,
a central island, background apps, timers, notifications, and desktop widgets.

## 3.1.2 — Power Menu Icons

Lock / moon / log-out / rotate-cw / power — each action now has its own dedicated Lucide
icon. The settings icon on restart and the power icon on logout have been swapped to their
correct counterparts. All icons are 30 px with full opacity and remain clearly visible
even when not selected. Actions and keyboard shortcuts are preserved.

## 3.1.1 — Dot Only

The right activity button now shows a single 6 px colored dot — no background, border,
sensor icons, or counts. The tap area is 25×26 px and a single shared menu is retained.
Active camera = green, microphone = amber, location = blue; when multiple sensors are
active, the highest-priority color is shown and the full list appears in the menu.
Idle state = gray; a warning color appears when the check is restricted.

## 3.1.0 — Unified Activity Menu

A compact activity pill replaces the `^` button on the right island. Tapping it opens
a single menu for microphone, camera, location, and background apps. Microphone =
amber, camera = green, location = blue. The app name and PID (if available) are shown.
The indicator disappears when activity ends; background app count remains. The separate
privacy dot on the central island has been removed. Apple contrast corrections are
preserved.

Detection limits:

- **pw-dump**: running PipeWire capture streams linked to an active sink.
  Music playback / output monitors are not counted as microphone; screen share is not camera.
- **/proc**: processes owned by the current user that have `/dev/videoN` open. This state
  is labeled "camera device open" — it does not confirm that frames are being captured.
  App name is resolved via PipeWire metadata when the app goes through a broker; the kernel
  FD check may show the broker itself in some cases.
- **GeoClue**: only the InUse / Active / DesktopId states of an existing service. No agent,
  location client, or permission is created; no coordinates are requested. IP/browser/in-app
  geolocation that bypasses GeoClue is not detected. If the app name is restricted, the
  active state is preserved and "name unavailable" is shown.
- If a permission, CLI, or service is missing, "unable to check" is shown — this does **not**
  mean nobody is using it. Stale snapshots are labeled.
- Only one read-only probe runs at a time. Polling interval is typically 2.5 s; results may
  be delayed on busy services. Polling is not a full security audit.

## 3.0.1 — Apple Colors & Icons

Active L/R buttons in Apple mode get black or white contrast for icon and label text based
on the background color. Inactive states remain neutral. SVGs are drawn with direct color;
icon appearance does not depend on a MultiEffect layer shader.
Real Qt pixel tests for five active colors were added for both Apple and native modes.

## Quick Install

Extract the archive, open a terminal inside the `HyprHub-Quickshell-v3.1.2` folder, and run:

```bash
bash setup.sh --desktop-look
```

Run as a regular user. The installer backs up your existing shell, copies new files, preserves
existing shortcuts and integrates them, then restarts the shell in the current Wayland session.
No `sudo` or package downloads required.
Prerequisites must already be installed: Quickshell, Hyprland, PipeWire/WirePlumber,
NetworkManager, and Python 3. For SFX: `pw-play` or `paplay`.

Shell-only update: `bash setup.sh`. Check mode: `bash setup.sh --check`.
Skip restart: `--no-restart`. Skip shortcuts: `--skip-shortcuts`.

## Fonts & Icons

- **HyprHub Sans** (based on Inter) and **HyprHub Mono** (based on JetBrains Mono).
- Four weights each plus **HyprHub Symbols** — 9 ready-to-use font files in total.
- 196 legacy glyph calls mapped to Lucide outlines; Nerd Fonts not required.
- UI SVG icons are managed through a single registry. Apple/native modes, L/R panels,
  menus, and text all share the same font system.

`--desktop-look` applies HyprHub fonts and Lucide control icons to the user's GTK 3/4,
qt5ct/qt6ct, and fontconfig profile. App logos are resolved via Papirus-Dark / Adwaita /
hicolor fallback. Qt apps must use the qt5ct/qt6ct platform integration; apps that manage
their own theme require separate configuration. Restart open apps after applying.
Cursor and wallpaper are not part of this profile.

The profile saves an exact backup of the previous files. To restore, pass the `backup`
path printed at install time:

```bash
python3 ~/.config/quickshell/scripts/system_appearance.py restore BACKUP_PATH
```

## Sounds

18 original short WAVs bundled. No external sound folder required.
Settings → Sound: master volume, UI sounds, notification sounds, and a test button.
Notifications respect DND; timer sound has its own independent volume.
Click/panel sounds are rate-limited — no sound fires on every keystroke. At most one
UI player and one alert player run simultaneously; no queue builds up.
Timer repeat is stopped by dismiss/mute and has a 10-minute hard cap.

## Five Reviewed Areas

1. **Diagnostics**: `~/.local/bin/hyprhub-shell diagnose` — restricted, read-only check
   with a local JSON report. It does not automate hardware testing.
2. **Bundled services**: wallpaper/thumbnail, clipboard, git, idle, printing, and recorder
   helpers are included; external CLIs are verified via `doctor`.
3. **Background apps**: right activity menu shows a SystemTray list/grid with open and
   native-menu actions. Telegram requires "Close to tray" enabled; this is not a full Linux
   process list. Pre-existing tray apps are not re-announced.
4. **Resources**: reduced motion, restricted hidden-panel monitoring, event-driven updates,
   slower fallback polling; network indicator is opt-in.
5. **Recovery**: Settings → Maintenance for settings export/import, undo, and shell rollback.
   Snapshot taken before import; history and private files are not exported.

Video recording via `wf-recorder`, wallpaper via `swww`, printing via CUPS/Poppler.
Features can be left unused if the optional dependency is not installed.

## Verification

`bash verify.sh` runs offline regression tests. Qt `qmlformat`/`qmllint` are required for
QML syntax and binding checks; Node.js is required for JS checks.
Optional Qt test: `RUN_QT_THEME_TESTS=1 bash verify.sh` (requires PySide6).
Results and known limitations: `VALIDATION.md`. Laptop smoke test: `SMOKE-TEST-UZ.md`.
Images in `preview/` are local component samples, not desktop screenshots.

Font/SVG sources, exact versions, and hashes: `assets/fonts/SOURCES.json`.
Inter/JetBrains Mono — OFL. Lucide — ISC. Derived fonts are renamed;
upstream licenses and existing project attribution notices are preserved.
