# Validation — v3.1.2 / 2026-10-26

Original supplied archive SHA-256: `0691eeeff395559104ef613fcc0fc2a5c37b4cc472da89dcc6ab8513af2fd278`

## Executed checks

- Qt qmlformat syntax parser: 205 QML files, zero failures.
- Delimiter scan: 205 QML files. UZ/EN locales: 910 aligned keys.
- All Python source compilation and Bash syntax checks passed.
- 81 Python tests: 16 backends, 7 settings, 17 previous release regressions,
  23 maintenance/backup/desktop regressions and 5 desktop-profile/audio integrity regressions, plus 13 privacy regressions. No tests skipped in this build.
- JavaScript suites: custom bar persistence, slider/preferences,
  tray arrival/removal/queue/dismissal and disabled-notice behavior.
- Real FFmpeg thumbnail/color-index generation from a local tiny PNG with a
  quoted shell-like filename. No shell expansion occurred.
- Real Poppler pdfinfo/pdftoppm preview of a local one-page PDF fixture.
- Installer: repeated installs, backups, retained fonts, failed fresh install
  cleanup and old shell/launcher restoration on simulated write failure.
- Settings: allowlisted export, full layout roundtrip, exact undo including
  originally absent files, rejection of invalid imports, symlink handling and
  rollback after simulated partial write failure.
- Recorder stop: process identity and stale PID behavior tested with mocks;
  no actual screen capture or live process signalling was performed.
- Shell rollback: exact backup selection and preservation of the outgoing
  shell were tested in temporary directories; no real desktop was restarted.
- Qt offscreen runtime: actual Prefs/Colors/Appearance/Motion/Shape/Fonts/
  Glass/Slider/Switch/Emerge/MorphSpring, maintenance controls/FileDialog objects
  and background grid/list components were loaded. Quickshell IO, tray and
  compositor services used explicit temporary stubs.
- Runtime assertions: preference readiness, native/Apple/native switching,
  open-theme-switch-close-reopen, reduced motion durations/clock holders and
  grid/list height changes. File dialogs were instantiated, not interactively
  operated with an OS document portal.

## Not executed here

A full real Quickshell/Hyprland shell startup, native tray menu focus,
Bluetooth pairing/routing, hardware brightness writes, swww display changes,
wf-recorder capture/finalization, physical CUPS printing and sleep/wake/power.
The build environment has no user desktop or laptop hardware. Runtime probe
code is supplied for read-only on-device checks; it does not certify untested
hardware or rendering behavior. Syntax parsing is not full C++ API type
validation. Stubbed component tests are not a full compositor test.

## Feature boundaries

- Standard integrations are bundled, but external binaries remain required.
- Device-specific legacy CAPT helpers remain optional extensions.
- Recorder GUI starts video-only capture only on an explicit user action.
- Reduced motion changes UI animation policy; no CPU/battery percentage gain
  has been measured or claimed.
- Export/import handles four settings/layout JSON files, not all user files.
- Shell-version rollback preserves the current state and Hyprland main config.
- Update checking uses local git refs only, without fetch/pull or deployment.

See SMOKE-TEST-UZ.md for the remaining on-device checks.

Final launcher and GTAVI wallpaper fallback edits received Bash syntax checks; the scoped-launcher regression was rerun successfully. These edits do not establish a live wallpaper/compositor test.

## v2.3.1 correction

The previous syntax-only qmlformat check missed the duplicate `visible` binding
in NetPanel reported by the user. It was not a successful full desktop test.
The bindings were merged. Qt qmllint duplicate-binding diagnostics are now
checked separately across all 203 QML files with a deliberately broken fixture
as a self-test. This is explicitly a targeted binding check, not a clean result
for all unavailable Quickshell import/type diagnostics.

The three value-source/binding combinations in Bye and WeatherCard were rewritten
with explicit animation targets. Their original form loaded in a minimal Qt test,
but the new form also removes their lint ambiguity.

## v2.4.0 clean UI

Removed informational footers, inline shortcut strips, static subtitles and
application descriptions from normal panels. Shared settings controls no longer
render helper/detail lines and their heights were reduced. Meaningful device
status, errors, selection values and actionable controls remain. Network footer
height was reduced while retaining Wi-Fi/Bluetooth tabs. Existing syntax,
duplicate-binding, backend, JavaScript and stubbed Qt component suites were run
on the changed source. A full live desktop visual review remains on-device.

## v3.0.0 icon update

Actual SVG status icons were rendered with Qt in a local reference panel. The
new BatteryStatusIcon was loaded in the existing stubbed Qt runtime harness;
negative/over-full levels clamp to 0/1, low-battery color and charging color were
asserted. All 203 QML files passed syntax and duplicate-binding checks. The
68 Python tests and JavaScript suites passed. Real UPower/compositor operation
remains an on-device test. Preview is a local fixture, not a live desktop capture.

## v3.0.0 font, icon, audio and install checks

- Nine bundled fonts loaded in real Qt; all 196 mapped symbols supported by
  HyprHub Sans, Mono and Symbols. Real Apple/native font switching checked.
- Actual Sfx.qml was loaded in the Qt harness with stubbed process IO/DND;
  no missing QML properties or type-load failures. No actual audio output claimed.
- JS executes actual SFX functions: master/category mute, DND, per-event
  deduplication, bounded voice admission, invalid paths, preview, timer handles,
  cancellation, pw-play and paplay command volume conversion.
- All 18 shipped PCM WAV files checked for format, duration, nonzero signal,
  bounded amplitude and quiet endpoints.
- Desktop profile applied inside temporary XDG trees: unrelated settings kept,
  exact original text restored, previously absent configs removed on restore,
  copy failure rollback and config symlink rejection checked.
- New setup.sh passes Bash syntax checks. Desktop activation/restart and real
  GTK/Qt applications still require the laptop smoke test.
- Previous five-stage regression suites rerun in full. Hardware audio, actual
  Telegram tray, Bluetooth, Wi-Fi, printer and compositor remain unverified here.

## 3.0.1 Apple icon contrast hotfix

Actual Hub ActionTile source was extracted into the Qt harness. Native and Apple
renderings of blue, green, purple, orange and red active tiles were sampled.
Each icon region contained at least 12 pixels differing from the tile fill by
more than 65/255 in an RGB channel. The bundled SVGs were pre-tinted and rendered
without MultiEffect layers on the software backend. Shared foreground selection
compares black/white luminance contrast after compositing the translucent fill.
All 203 QML syntax/binding checks, 68 Python regressions, JS suites and existing
Qt lifecycle checks passed again. The preview is a local fixture; actual laptop
GPU and full compositor operation remain untested.

## 3.1.0 activity and privacy

- 205 QML files passed syntax parsing and duplicate-binding lint, including the
  new ActivityIndicator and PrivacyList. UZ/EN: 910 aligned translation keys.
- 81 Python tests in total (68 previous + 13 privacy regression cases).
- Privacy backend fixtures: active capture attribution, idle/unlinked streams,
  playback/monitor rejection, camera vs screen-share, same-user video FDs, bounded
  scans, PID deduplication, idle PipeWire broker exclusion, GeoClue active/idle/
  missing/denied attribution and explicit unsupported states. GeoClue commands
  assert no D-Bus activation, coordinate query or location client creation.
- Actual Privacy singleton, PrivacyList and ActivityIndicator loaded in real Qt
  with stubbed process IO. Injected mic/camera/location snapshots verified sensor
  flags, pill expansion, menu height, close/removal and unknown-state indicator.
- Existing Apple/native pixel contrast, font coverage, SFX, lifecycle and previous
  five-stage maintenance regressions rerun successfully.
- preview/privacy-activity.png is an actual component rendering using synthetic
  Browser/OBS/Maps/tray fixtures, not evidence of hardware capture on a laptop.
- On this host the real read-only probe returned explicit unsupported/partial
  states. No microphone/camera was opened and no location was requested.
- Full laptop PipeWire/V4L2/GeoClue service, native tray menus and compositor
  behavior remain on-device checks. Coverage boundaries are in README.md.

Implementation references: [GeoClue Manager](https://www.freedesktop.org/software/geoclue/docs/gdbus-org.freedesktop.GeoClue2.Manager.html),
[GeoClue Client](https://www.freedesktop.org/software/geoclue/docs/gdbus-org.freedesktop.GeoClue2.Client.html).

## 3.1.1 dot-only activity control

ActivityIndicator is now a transparent Item containing one 6px dot. Background,
border, SVG sensor icons and tray count were removed from this control. The
25x26px input area and menu activation remain. Existing Qt privacy regression
checks were updated for constant width and active/unknown dot colors; actual
components and Apple/native icon pixel checks passed. All 205 QML files parsed.
No new hardware capability or real desktop validation is claimed.

## 3.1.2 power menu icon correction

PowerMenu maps lock/sleep/logout/reboot/shutdown to lock/moon/log-out/rotate-cw/
power respectively. Five distinct canonical SVGs resolve through the registry.
Actual Qt SVG rasterization at 30px verified visible pixels in every icon, and
a local preview was rendered. All 205 QML files passed syntax parsing. Only icon
names, icon size/foreground/opacity and documentation changed; no session/power
action was executed or changed. Other regression results above refer to their
respective preceding builds.
