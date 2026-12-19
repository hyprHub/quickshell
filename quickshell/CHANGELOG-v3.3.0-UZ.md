# HyprHub Complete v3.3.0 — O‘zgarishlar

- **Kursor (Quickshell / Qt5 / Qt6 / GTK3 / GTK4 / Hyprland / XWayland):**
  - `bin/hyprhub-shell` ishga tushishidan oldin `~/.config/hypr/hyprhub-cursor.json` (yoki `gsettings`) dan `XCURSOR_THEME`, `XCURSOR_SIZE`, `HYPRCURSOR_THEME`, `HYPRCURSOR_SIZE` ni eksport qiladi.
  - `scripts/cursor_theme.py` endi `~/.icons/default/index.theme`, `~/.local/share/icons/default/index.theme`, `~/.config/gtk-3.0/settings.ini`, `~/.config/gtk-4.0/settings.ini`, `~/.Xresources` (`xrdb -merge`) ni yangilaydi va `dbus-update-activation-environment` hamda `systemctl --user set-environment` ga barcha 4 ta o‘zgaruvchini uzatadi.
  - `bin/set-cursor.sh` `cursor_theme.py` bilan birlashtirildi.
  - `hyprland.lua` da `pcall(require, "hyprhub.cursor")` `hl.on("hyprland.start", ...)` dan oldinga ko‘chirildi.
- **Fon ilovalari (`BackgroundAppsList.qml`):**
  - `⋮` menyu tugmasi `z: 5` qatlamga chiqarilib, `HyprlandFocusGrab` menyu ochilganda vaqtincha to‘xtatiladi.
  - To‘g‘ridan-to‘g‘ri **yopish (`×`)** tugmasi qo‘shildi (`services/BackgroundApps.qml` dagi xavfsiz `closeItem()` orqali).
- **Tungi o‘qish rejimi (`NightRead`):**
  - `panels/HubPanel.qml` ga ko‘rinadigan **Tungi o‘qish ON/OFF** tugmasi qo‘shildi.
  - `services/NightRead.qml` da `wlsunset -T (temp + 1) -t temp` tuzatildi.
- **Avvalgi jonli tuzatishlar (v3.2.0 dan keyingi):**
  - `panels/AudioPanel.qml` dagi takroriy `onShownChanged` birlashtirildi.
  - `shell.qml` ga `nightread` va `brightness` `IpcHandler` lari qo‘shildi.
  - `scripts/sysmon.py` GPU yuklamasini real i915 RC6 residency delta bo‘yicha hisoblaydi.
