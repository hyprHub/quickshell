# Hissa qo‘shish (Contributing)

HyprHub Shell loyihasiga hissa qo‘shmoqchi bo‘lsangiz:

1. Repozitoriyni fork qiling va yangi branch oching (`git checkout -b fix/qisqa-nom`).
2. Har bir o‘zgarishni kichik va tushunarli qilib bajaring.
3. Pull Request yuborishdan oldin mahalliy tekshiruvlarni ishga tushiring:
   ```bash
   bash -n install.sh
   find quickshell/scripts -name '*.py' -exec python3 -m py_compile {} +
   (cd quickshell && sha256sum -c --quiet CHECKSUMS.sha256)
   ```
4. UI matnlarida bezakli o‘rta nuqta (`·`) ishlatmang va mavjud foydalanuvchi tugmalarini sababsiz o‘zgartirmang.
5. Xavfsizlikka e‘tibor bering: Python skriptlarda `shell=True` ishlatmang, fayl yozishda symlinklarni rad eting va atomik yozishdan foydalaning.
6. Jonli Wayland/Hyprland muhitida tekshirilmagan narsalarni PR tavsifida ochiq yozing.
