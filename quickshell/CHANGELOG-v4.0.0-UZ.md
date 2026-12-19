# HyprHub Shell v4.0.0

## Avtonom Desktop PC va Laptop qo'llab-quvvatlashi

- **Yangi apparat aniqlagich (`scripts/hw_profile.py`)**:
  - `Laptop` vs `Desktop PC` ni `/sys/class/power_supply/BAT*` va `/sys/class/backlight/*` orqali avtomatik aniqlaydi.
  - GPU turini `/sys/class/drm/card*/device/vendor` (va ixtiyoriy `lspci`) orqali aniqlaydi:
    - **Intel** (`0x8086`): `LIBVA_DRIVER_NAME=iHD`
    - **AMD / Radeon** (`0x1002`): `LIBVA_DRIVER_NAME=radeonsi`
    - **NVIDIA / RTX** (`0x10de`): `LIBVA_DRIVER_NAME=nvidia`, `GBM_BACKEND=nvidia-drm`, `__GLX_VENDOR_LIBRARY_NAME=nvidia`, `NVD_BACKEND=direct`
    - **Hybrid (Intel + NVIDIA / AMD + NVIDIA)**: barqaror iGPU (`iHD` / `radeonsi`) va PRIME offload yo'riqnomasi
  - Natija `~/.config/hyprhub/hardware.json` va `~/.config/hypr/hyprhub/hardware.lua` fayllariga atomik yoziladi (symlink rad etiladi).
- **Universal `hyprland.lua`**: qattiq yozilgan Intel `iHD` qatori olib tashlandi va `pcall(require, "hyprhub.hardware")` ga o'tkazildi.
- **`install.sh` v4.0.0**:
  - O'rnatish paytida apparat profilini yaratib, terminalda aniq hisobot chiqaradi.
  - Desktop PC (batareya/backlight yo'q) da birinchi o'rnatishda `dimEnabled: false` va `showBattery: false` qo'yiladi.
  - Mavjud `lock-config.json` va `hyprhub-cursor.json` yangilanishda saqlanib qoladi.
  - Symlink himoyasi, to'liq backup va rollback saqlandi. Paketlarni o'zidan-o'zi o'rnatmaydi, faqat tavsiya qiladi.
