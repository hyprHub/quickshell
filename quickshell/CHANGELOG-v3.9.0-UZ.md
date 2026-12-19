# HyprHub Shell v3.9.0

## Nimalar qo'shildi

- **Sozlamalarda to'liq `Avto-qulf va hyprlock` bo'limi (`panels/Settings.qml`)**:
  - `Avto-qulf (hypridle)` yoqish/o'chirish va qulflash vaqti chiplari (`1 / 2 / 3 / 5 / 10 / 15 / 30` daq).
  - `Ekranni o'chirish (DPMS)` va o'chirish vaqti chiplari (`qulfdan +1 / +2 / +5 / +10` daq).
  - `Yorug'likni pasaytirish` (`30 / 60 / 90` s oldin).
  - `Uxlashdan oldin qulflash` va `Ekran yoqilganda qulfni saqlash` tugmalari.
  - `hyprlock` ko'rinishi: fon turi (`Ekran rasmi` / `Hozirgi fon` / `Qora rang`), xiralashtirish (`Yo'q / 2x / 3x / 4x`), soat o'lchami (`64 / 76 / 86 / 98 px`), `O'zbekcha sana`, `Foydalanuvchi nomi`, `Batareya ko'rsatkichi`, `Klaviatura tili`, `Silliq animatsiyalar` va parol maydoni matni (`Parolni kiriting` / `Kodingiz` / `Qulf ochish`).
  - `Qo'llash`, `Qulflash` va `Standart` tugmalari hamda haqiqiy holat/xato satri.
- **Yagona konfiguratsiya manbai (`scripts/lock_config.py`, `services/LockConfig.qml`)**:
  - Barcha qiymatlar `~/.config/hyprhub/lock-config.json` da tekshirilib atomik tarzda saqlanadi va `hypridle.conf` hamda `hyprlock.conf` fayllari shu yerdan yaratiladi.
  - Mantiqiy cheklovlar majburiy qo'llanadi (`screenOffMinutes >= lockMinutes`, `dimLeadSec < lockMinutes * 60`, ruxsat etilgan qiymatlar diapazoni, symlink rad etish).
  - `install.sh` yangilanishda mavjud `~/.config/hyprhub/lock-config.json` sozlamangizni saqlab qoladi.
