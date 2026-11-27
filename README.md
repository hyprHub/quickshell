# HyprHub Shell 3.1.2

Quickshell / Hyprland uchun yagona UI: Apple/native temalar, L/R panellar,
markaziy island, fon ilovalari, taymer, bildirishnomalar va ish stoli vidjetlari.

## 3.1.2 — Power menyu ikonlari

Lock / moon / log-out / rotate-cw / power — har bir amalga mos alohida Lucide
ikon. Restartdagi settings va logoutdagi power belgisi almashtirildi. Barcha
ikonlar 30px va to‘liq opacity; tanlanmagan holatda ham aniq ko‘rinadi.
Amallar va klaviatura shortcutlari saqlangan.

## 3.1.1 — Faqat nuqta

O‘ng faollik tugmasida endi bitta 6px rangli nuqta: fon, chegara, sensor ikonlari
va son yo‘q. Bosish maydoni 25×26px, bitta umumiy menyu saqlangan. Faol kamera
yashil, mikrofon to‘q sariq, joylashuv ko‘k; bir nechta sensor ishlasa shu
ustuvorlikda bitta rang ko‘rinadi, to‘liq ro‘yxat menyuda. Bo‘sh holat kulrang;
tekshiruv cheklanganida ogohlantirish rangi chiqadi.

## 3.1.0 — Yagona faollik menyusi

O‘ng islanddagi `^` o‘rnida ixcham faollik pill’i. Bosish bilan mikrofon,
kamera, joylashuv va fon ilovalari bitta menyuda ochiladi. Mikrofon — to‘q sariq,
kamera — yashil, joylashuv — ko‘k. Ilova nomi va mavjud bo‘lsa PID ko‘rsatiladi.
Faollik tugaganda belgi yo‘qoladi; fon ilovalari soni qoladi. Markaziy islanddagi
alohida privacy dot olib tashlandi. Apple kontrast tuzatishlari saqlangan.

Aniqlash chegaralari:

- `pw-dump`: ishlayotgan, faol link bilan bog‘langan PipeWire capture streamlari.
  Musiqa ijrosi/output monitor mikrofon hisoblanmaydi; screen share kamera emas.
- `/proc`: shu foydalanuvchining `/dev/videoN` ochgan processlari. Bu holat
  “kamera qurilmasi ochiq” deb belgilanadi; kadr olinayotgani tasdiqlanmaydi.
  Broker orqali ishlagan ilova nomi PipeWire metadata orqali olinadi; kernel FD
  tekshiruvi ayrim hollarda brokerning o‘zini ko‘rsatishi mumkin.
- GeoClue: faqat mavjud xizmatning InUse/Active/DesktopId holatlari. Agent,
  yangi location client yoki permission yaratilmaydi, koordinatalar so‘ralmaydi.
  GeoClue orqali o‘tmaydigan IP/browser/ilova ichki geolokatsiyasi aniqlanmaydi.
  Ilova nomi cheklansa, faol holat saqlanadi va nom mavjud emasligi ko‘rsatiladi.
- Permission, CLI yoki service yetishmasa “tekshirib bo‘lmadi” ko‘rsatiladi;
  bu holat “hech kim ishlatmayapti” degani emas. Eskirgan snapshot belgilanadi.
- Bir vaqtda faqat bitta read-only probe. Odatda 2.5 soniya oralig‘ida tekshiradi;
  band xizmatlarda natija kechikishi mumkin. Polling to‘liq xavfsizlik auditi emas.

## 3.0.1 — Apple ranglari va ikonlar

Apple rejimidagi faol L/R tugmalarda ikon va matn fon rangiga qarab qora/oq
kontrast oladi. Faol bo‘lmagan holatlar neytral. SVGlar rang bilan bevosita
chiziladi; ikon ko‘rinishi MultiEffect layer shaderiga bog‘liq emas.
Apple/native rejimlarida besh faol rang bo‘yicha real Qt piksel sinovi qo‘shildi.

## Oson o‘rnatish

Arxivni oching, ichidagi `HyprHub-Quickshell-v3.1.2` papkasida terminal ochib:

```bash
bash setup.sh --desktop-look
```

Oddiy foydalanuvchi sifatida ishlating. O‘rnatuvchi shellni zaxiralaydi, yangi
fayllarni ko‘chiradi, mavjud shortcutlarni saqlab integratsiya qiladi va Wayland
sessiyasida shu shellni qayta boshlaydi. `sudo` yoki paket yuklash talab qilmaydi.
Kerakli dasturlar oldindan o‘rnatilgan bo‘lishi kerak: Quickshell, Hyprland,
PipeWire/WirePlumber, NetworkManager va Python 3. SFX uchun `pw-play` yoki `paplay`.

Faqat shellni yangilash: `bash setup.sh`. Tekshirish: `bash setup.sh --check`.
Qayta boshlamaslik: `--no-restart`; shortcutlarni qo‘shmaslik: `--skip-shortcuts`.

## Shriftlar va ikonlar

- Inter asosida **HyprHub Sans**, JetBrains Mono asosida **HyprHub Mono**.
- To‘rttadan og‘irlik va alohida **HyprHub Symbols**: jami 9 tayyor shrift.
- 196 eski glyph chaqiruvi Lucide konturlariga moslashtirilgan; Nerd Font kerak emas.
- UI SVG ikonlari bitta registry orqali boshqariladi. Apple/native, L/R panellar,
  menyular va GTAVI matnlari yagona font tizimidan foydalanadi.

`--desktop-look` foydalanuvchining GTK 3/4, qt5ct/qt6ct va fontconfig profiliga
HyprHub shriftlari va Lucide boshqaruv ikonlarini qo‘llaydi. Ilova logotiplari
Papirus-Dark/Adwaita/hicolor merosi orqali olinadi. Qt ilovasi qt5ct/qt6ct platform
integratsiyasidan foydalanishi kerak; o‘z temasini boshqaradigan ilovalar alohida
sozlanadi. Dasturlarni qayta oching. Kursor va wallpaper bu profilga kirmaydi.

Profil oldingi fayllarning aniq nusxasini saqlaydi; o‘rnatishda chiqarilgan
`backup` manzilini quyidagiga bering:

```bash
python3 ~/.config/quickshell/scripts/system_appearance.py restore BACKUP_MANZILI
```

## Ovozlar

18 original qisqa WAV paket ichida. Tashqi tovush papkasi kerak emas.
Settings → Sound: umumiy ovoz/volume, UI ovozlari, bildirishnoma ovozlari va sinash.
Bildirishnomalar DNDga amal qiladi; taymer ovozi alohida volume bilan boshqariladi.
Bosish/panel ovozlari cheklangan; har tugma yozilganda ovoz yo‘q. Bir vaqtda
ko‘pi bilan bitta UI va bitta alert player ishlaydi, navbat yig‘ilmaydi.
Taymer takrori dismiss/mute bilan to‘xtaydi va 10 daqiqalik maksimal chegaraga ega.

## Qayta ko‘rilgan besh bosqich

1. Diagnostika: `~/.local/bin/hyprhub-shell diagnose` — chegaralangan, read-only
   tekshiruv va mahalliy JSON hisobot. U hardware sinovini avtomatlashtirmaydi.
2. Bundled xizmatlar: wallpaper/thumbnail, clipboard, git, idle, printing va
   recorder helperlari paket ichida; tashqi CLIlar `doctor` orqali tekshiriladi.
3. Fon ilovalari: o‘ng faollik menyusida SystemTray ro‘yxati/grid, ochish va native
   menyu. Telegramda “Close to tray” yoqilishi kerak; bu barcha Linux processlari
   ro‘yxati emas. Oldindan mavjud tray ilovalari qayta e’lon qilinmaydi.
4. Resurslar: reduced motion, yashirin panel monitoringini cheklash, hodisaga
   asoslangan yangilanishlar, sekinroq fallback polling; tarmoq indikatoriga opt-in.
5. Tiklash: Settings → Maintenance’da settings export/import, undo va shell
   rollback. Importdan oldin snapshot; history va maxfiy fayllar eksport qilinmaydi.

Video yozish `wf-recorder`, wallpaper `swww`, printer CUPS/Poppler orqali.
Qo‘shimcha vositalar kerak bo‘lmasa mos funksiyani ishlatmaslik mumkin.

## Tekshirish

`bash verify.sh` offline regressiyalarni ishga tushiradi. QML sintaksisi va
binding tekshiruvi uchun Qt `qmlformat`/`qmllint`, JS uchun Node.js kerak.
Ixtiyoriy Qt test: `RUN_QT_THEME_TESTS=1 bash verify.sh` (PySide6).
Natijalar va cheklovlar `VALIDATION.md`; laptop sinovi `SMOKE-TEST-UZ.md`.
`preview/` rasmlari mahalliy komponent namunalari, desktop screenshotlari emas.

Font/SVG manbalari, aniq versiya va hashlar `assets/fonts/SOURCES.json`da.
Inter/JetBrains Mono — OFL, Lucide — ISC. Hosila fontlar qayta nomlangan;
upstream litsenziyalar va mavjud loyiha mualliflik yozuvlari saqlangan.
