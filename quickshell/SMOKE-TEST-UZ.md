# Noutbukdagi yakuniy tekshiruv — v2.4.1

## 1. Ishga tushish

1. `hyprctl configerrors` natijasini tekshiring.
2. `~/.local/bin/hyprhub-shell status`: bitta kerakli shell nusxasi ishlasin.
3. Settings → Xizmat va zaxira → Desktop diagnostikasi. Xato/missing soni va
   JSON yo‘lini ko‘ring. Yoki `~/.local/bin/hyprhub-shell diagnose`.
4. `doctor` aytgan vositalarni funksiyasiga qarab o‘rnating; yetishmagan
   komponent “ishladi” deb ko‘rsatilmasin.

## 2. UI va Apple/native

1. Default → Apple → Default almashtiring; L/R, Settings, launcher, audio,
   Wi-Fi, notification va tray fonlarini solishtiring.
2. Panel ochiq turganda temani almashtiring, keyin yoping/oching.
3. Top → bottom → top bar bilan panellar va trayni sinang.
4. Yorqinlik chap/markaz/o‘ng nuqtalarini backend status bilan solishtiring.
5. SFX 1 → 0.65 va scale 1 → 1.25 o‘zgarishlari restartdan keyin saqlansin.
6. “Kam harakat”ni yoqing: morph/springlar o‘chsin, yopiq panel qayta ochilsin,
   mavjud tema va qurilma boshqaruvlari ishlashda davom etsin.

## 3. Background panel

1. Barda bitta caret tursin; bosganda tray ilovalari grid ochilsin.
2. Grid ↔ Ro‘yxat tanlang; barcha ilovalar scroll bilan ochilsin.
3. Telegram “Show tray icon/Close to tray” yoqilgan holda oynasini yoping;
   qator yoki ikonka orqali qayta oching. `⋮` menyusini sinang.
4. Xabarlarni o‘chirib yangi tray ilovasini oching: xabar bo‘lmasin. Qayta
   yoqqanda o‘sha eski hodisa keyin ko‘rsatilmasin.
5. Tray ilovasidan Quit qiling: ro‘yxat va count kamayishi kerak.

## 4. Ichki desktop yordamchilari

1. swww-daemon ishlaganda wallpaper tanlang. Fon va current-wallpaper fayli
   faqat muvaffaqiyatli qo‘yilgandan keyin yangilansin; xatoda markaziy
   island xabar bersin. Apostrofli fayl nomini ham sinang.
2. L/R paneldan qisqa ekran yozuvini boshlang/to‘xtating; MKV ochilishini va
   recorder indikatori tugashini tekshiring. Boshqa recorderga tegmasin.
3. Printer ulangan bo‘lsa avval PDF preview, keyin o‘zingiz tanlab test bosma
   bajaring. Hech narsa avtomatik bosmaga yuborilmaydi.
4. Audio chiqishini laptop/Bluetooth almashtiring; faol ilovaning ovozi ham
   tanlangan sinkka o‘tsin.
5. Tashqi hypridle bilan uyqu/lid/wake-lock’ni alohida tekshiring.

## 5. Eksport/import/tiklash

1. Sozlamalarni eksport qiling. JSON faqat to‘rtta settings/layout faylini
   saqlasin; notification/clipboard tarixi bo‘lmasin.
2. Bar yoki tema tanlovini o‘zgartiring; eksportni import qiling va eski
   tanlov qaytsin. Avtomatik snapshot yo‘lini tekshiring.
3. Oxirgi settings nusxasini tiklashni sinang.
4. Shell rollback’ni faqat qaytmoqchi bo‘lgan aniq backupni tanlab bajaring.
   Joriy shellning yangi backupi saqlanganini tekshiring. Rollback state yoki
   Hyprland asosiy faylini almashtirmaydi.

Xato logi: `hyprhub-shell logs`. Foreground debug uchun avval `stop`, so‘ng
`debug`. Power menyusini ochiq ishlaringizni saqlagandan keyin sinang.

## Clean UI

- Settings, L/R, tray, Wi-Fi, audio, launcher, files, notifications, wallpaper va
  power panellarida pastki yordam/shortcut satrlari bo‘lmasin.
- Bo‘sh footer joylari, kesilgan sarlavha va ortiqcha scroll yo‘qligini tekshiring.
- Tab, slider, import/export, hold-to-power va qurilma tanlash ishlashda davom etsin.
- Haqiqiy error/status xabarlari hali ko‘rinsin; Apple/native ikkalasini sinang.

## Status ikonkalari

- Wi-Fi, caret, bell va power oq/aniq ko‘rinsin; ayniqsa caret qora bo‘lmasin.
- Batareya ko‘rsatkichi UPower foiziga mos kelsin; adapter ulash/uzishda rangni sinang.
- Ilova/tray logolari o‘z holida qolsin; yangi caret oldingidek tray panelini ochsin.

## 3.0.0: font / icon / SFX

- `bash setup.sh --desktop-look`; backup manzilini saqlang, ilovalarni qayta oching.
- Apple/native almashtiring: L/R panellar, settings va island font/iconlari mosligini ko‘ring.
- Sound → sinash; master mute, UI/notification toggles, volume va DNDni tekshiring.
- 5 soniyali taymerni repeat bilan yoqing: ovoz takrorlansin, dismiss darhol to‘xtatsin.
- UI tugmalarni tez bosing: ovozlar navbati yig‘ilmasin. `pw-play` bo‘lmasa xato ko‘rinsin.
- GTK/Qt ilovalarini qayta oching; profil restore asl sozlamalarni qaytarishini tekshiring.

## 3.1.0: yagona faollik menyusi

- O‘ng pill’ni bosing: mikrofon, kamera, joylashuv va fon ilovalari bir menyuda.
- Telegram/Firefox orqali mikrofonni yoqing: ilova nomi va to‘q sariq mic chiqsin.
- Kamera ilovasini oching: yashil kamera; yopilgach keyingi snapshotda yo‘qolsin.
- Faqat musiqa qo‘ying yoki ekran ulashing: mic/camera deb noto‘g‘ri ko‘rsatilmasin.
- GeoClue ishlatadigan ilovada location yoqing; xizmat yo‘q bo‘lsa bu ochiq yozilsin.
- Mic + camera + location bir vaqtda: uch belgi bitta pill’da, nomlar menyuda.
- Barni pastga ko‘chiring va markaziy islandni o‘chiring: faollik menyusi ishlasin.
- Apple/native almashtiring, menyuni scroll qiling; tray activate/native menu saqlansin.
