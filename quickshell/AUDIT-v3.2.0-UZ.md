# HyprHub Quickshell v3.2.0 — Arxitektura, Xavfsizlik va Dizayn Yangilanishi

Ushbu nashr mavjud **v3.1.2** zaxira nusxasi asosida barcha foydalanuvchi sozlamalari, shriftlar, ovozlar va ikonkalarni saqlagan holda tayyorlandi.

## Tuzatilgan xavfsizlik va mantiqiy muammolar

1. **`bin/set-cursor.sh` (Critical → Tuzatildi)**
   - `/home/grid` hardcoded yo'llari `$XDG_CONFIG_HOME` / `$HOME` ga almashtirildi.
   - `THEME` va `SIZE` uchun qat'iy allowlist tekshiruvi qo'shildi (Lua, JSON, `sed` va bash arithmetic injection bloklandi).
   - `mktemp` fayllari `trap` orqali tozalanadi, symlink ustiga yozish bloklandi.
   - Endi asosiy `hyprland.lua` qayta yozilmaydi — faqat `hyprhub/cursor.lua` va `hyprhub-cursor.json` boshqariladi.
2. **`panels/Clipboard.qml` (High → Tuzatildi)**
   - `cliphist` ID qiymatlari `/^\d+$/` orqali tekshiriladi va shell string concatenation o'rniga xavfsiz positional argumentlar (`"$1"`) ishlatiladi.
3. **`overlays/NotificationCard.qml` (High → Tuzatildi)**
   - Skrinshot nusxalashda `wl-copy` buyrug'i positional argument (`"$1"`) bilan chaqiriladi.
4. **`panels/CursorSettings.qml` (High → Tuzatildi)**
   - `/home/grid/.local/bin/set-cursor.sh` o'rniga tekshirilgan `scripts/cursor_theme.py` backendiga ulandi.
5. **`services/Dnd.qml` (Medium → Tuzatildi)**
   - `sh -c` olib tashlandi; to'g'ridan-to'g'ri `touch` / `rm` argv chaqiruviga o'tkazildi.
6. **`services/Weather.qml` va `services/Vpn.qml` (Medium → Tuzatildi)**
   - `curl` ga `--proto '=https'` qo'shildi; `Weather.qml` da `encodeURIComponent()` bilan URL xavfsiz kodlanadi.
7. **`bin/protect-eyes.sh` (High → Tuzatildi)**
   - `flock` single-instance himoyasi qo'shildi, cheksiz stale `break_active` sikli bartaraf etildi.
   - Noto'g'ri `hyprctl dispatch lock` o'rniga `pgrep -x hyprlock` bilan himoyalangan `hyprlock` chaqiriladi.
8. **`scripts/install.py` (Medium → Tuzatildi)**
   - `bin/` skriptlarini `~/.local/bin/` ga nusxalashda eski fayllar zaxiralanadi va symlinklar ustiga yozilmaydi.

## Dizayn va matn yaxshilanishlari

- `lang/en.json`, `lang/uz.json` va `panels/CursorSettings.qml` dagi ortiqcha `·` bezak ajratuvchilari toza tipografik ajratuvchilarga almashtirildi.
- `en.json` va `uz.json` kalitlari 100% mosligi tekshirildi.

## Companion `hyprland.lua` tuzatishlari

- `swaync` va `swayosd-server` bilan Quickshell bildirishnoma/OSD ziddiyati olib tashlandi.
- DBus / `systemctl --user` muhit eksporti `quickshell` dan oldin sinxron bajariladi.
- `blur.passes = 0` → `passes = 2` (Intel Iris Xe da haqiqiy blur).
- `SUPER + M` to'g'ridan-to'g'ri `pkill Hyprland` o'rniga xavfsiz `hl.dsp.exit()` ga o'zgartirildi.
- Screenshot tugmalari (`PRINT`, `ALT + S`) papka yaratadi va `slurp` bekor qilinganda toza to'xtaydi.
- `require("hyprhub.cursor")` ni bosib ketuvchi oxirgi 4 ta `hl.env("XCURSOR_...")` qatori olib tashlandi.

## O'rnatish

```bash
unzip HyprHub-Quickshell-v3.2.0.zip
cd HyprHub-Quickshell-v3.2.0
bash setup.sh --desktop-look
```

## Qamrov va cheklovlar

Offline Python/Node/Bash tekshiruvlari va yangi `scripts/test_security_v32.py` regressiya testlari to'liq o'tkazildi.
Grafik QML runtime (`qmllint`, `qmlformat`, Hyprland sessiyasidagi jonli render) ushbu sandbox muhitida o'rnatilmaganligi sababli noutbukda `bash verify.sh` va `SMOKE-TEST-UZ.md` bo'yicha tekshirish tavsiya etiladi.
