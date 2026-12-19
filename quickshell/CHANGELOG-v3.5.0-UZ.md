# HyprHub Complete v3.5.0 — Dizayn va Animatsiya Yangilanishi

- **Silliq va vazmin animatsiya tizimi (`design/Motion.qml`):** Haddan tashqari sakrovchi egri chiziqlar (`1.28–1.45` overshoot) va zaif damping (`0.34`, `0.60`) o‘rniga tabiiy sekinlashuv va yuqori damping (`0.80–0.92`) o‘rnatildi; davomiyliklar ixchamlashtirildi (`fast: 130–150 ms`, `base: 200–220 ms`, `slow: 300–320 ms`, `stagger: 18 ms`). `reducedMotion` to‘liq qo‘llab-quvvatlanadi.
- **Toza UI/UX (dekorativ belgilarsiz):** Barcha QML va JSON fayllaridan sun’iy ajratkich (`·`) belgisi olib tashlandi va o‘rniga tabiiy `—` / bo‘shliq ishlatildi.
- **HubPanel sayqallanishi (`panels/HubPanel.qml`):** `EKRAN REJIMI` kabi majburiy katta harflar tabiiy yozuv uslubiga (`Ekran rejimi`) o‘tkazildi, `Monitor` va `Fonda ishlayotganlar` bo‘limlariga silliq `OutCubic` ochilish o‘tishi qo‘shildi.
