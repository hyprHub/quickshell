# HyprHub Shell v3.8.0

## Nimalar qo'shildi va tuzatildi

- **5 daqiqa harakatsizlikda avtomatik qulf (`hyprland/hypridle.conf`)**:
  - 4 daqiqa (240s): ekran yorug'ligi muloyim 20% ga pasayadi (`brightnessctl` mavjud bo'lsa).
  - 5 daqiqa (300s): `loginctl lock-session` orqali `hyprlock` ishga tushadi va qulf holatida qoladi.
  - 6 daqiqa (360s): ekran o'chiriladi (`dpms off`). Ekran qayta yoqilganda yoki tizim uxlashdan uyg'onganda (`after_sleep_cmd`, `on-resume`, `inhibit_sleep = 3`) `hyprlock` darhol faol holda qoladi.
- **HyprHub dizayniga mos `hyprlock` (`hyprland/hyprlock.conf`)**:
  - `design/Colors.qml` palitrasi (`#0c0f16`, `#181c27`, `#d7dcf5`, `#aab2cf`, `#91b9f8`, `#ed91aa`).
  - `HyprHub Mono` va `HyprHub Sans` shriftlari `install.sh` orqali `~/.local/share/fonts/hyprhub/` papkasiga o'rnatiladi va `fc-cache -f` chaqiriladi.
  - O'zbekcha sana va batareya ko'rsatkichi (`bin/hyprhub-lock-status`), silliq `glide` animatsiyalar, `immediate_render = true` va `ignore_empty_input = true`.
- **Yagona qulf skripti (`bin/hyprhub-lock`)**: `lock`, `wake` va `status` rejimlari, takroriy `hyprlock` nusxalarining oldini olish. `scripts/lock.sh` ham unga yo'naltirildi.
- **`hyprland.lua` va `services/Prefs.qml`**:
  - `hypridle` avtomatik ishga tushiriladi.
  - `SUPER + L` endi `~/.local/bin/hyprhub-lock lock` ni chaqiradi.
  - Standart qiymatlar yangilandi: `idleLockSec: 300`, `idleScreenOffSec: 360`, `idleDimLeadSec: 60`.
- **`install.sh` yangilandi**: `hypridle.conf`, `hyprlock.conf` zaxirasi va o'rnatilishi, shriftlarni fontconfig ga qo'shish, eski `protect-eyes.sh` jarayoni va `~/.cache/protect-eyes` keshini tozalash, jonli sessiyada `hypridle` ni qayta ishga tushirish.
