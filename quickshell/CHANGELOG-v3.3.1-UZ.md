# HyprHub Complete v3.3.1 — O‘zgarishlar

- **Sozlamalarda Tungi o‘qish rejimi (`panels/Settings.qml`):** ON/OFF tugmasi, `2200K–5500K` rang harorati slaydberi, 3 ta tayyor rejim (`2700K`, `3200K`, `4200K`) va faol mexanizm (`hyprsunset` / `wlsunset` / `QML overlay`) ko‘rsatkichi qo‘shildi.
- **Fon ilovalari (`panels/BackgroundAppsList.qml`):** `pkill` asosidagi majburiy yopish olib tashlandi; har bir ilovaning o‘z `StatusNotifierItem` DBus tray menyusi (`QsMenuOpener`) to‘g‘ridan-to‘g‘ri qator ostida ichki menyu sifatida ochiladi (`HyprlandFocusGrab` bilan to‘qnashuv yo‘q).
- **O‘ng yon yordam paneli (`overlays/Quick.qml`):** Bir-biriga zid `Spring` + `Bezier` animatsiyalar o‘rniga o‘ng chetga mahkamlangan (`anchors.right`) yagona silliq `OutCubic` (`180 ms`) animatsiya qo‘yildi, `y` ekran ichida cheklandi va qayta hover bo‘lganda `closeDelay.stop()` chaqiriladi.
