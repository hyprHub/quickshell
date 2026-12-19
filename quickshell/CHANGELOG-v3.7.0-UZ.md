# HyprHub Complete v3.7.0 — Ko‘z himoyasi (native Quickshell)

- **`services/EyeCare.qml`:** `protect-eyes.sh` o‘rniga to‘liq Quickshell ichidagi yagona xizmat yaratildi. `eyecare.json` ga sozlamalarni saqlaydi (`enabled`, `workMinutes`, `breakMinutes`, `lockOnBreak`). Uyqu/rebootdan keyin soat sakraganda taymerni avtomatik nolga qaytaradi (eski `1121 daqiqa` xatosi bartaraf etildi). `IpcHandler` (`eyecare`) mavjud.
- **`overlays/EyeCareOverlay.qml`:** Silliq `OutCubic` ochilish/yopilish bilan sokin tanaffus ekrani (`+5 daqiqa`, `Tugatish`, `Esc`).
- **Dynamic Island integratsiyasi:** `IslandConfig.qml` (`srcEyeCare`) va `IslandSources.qml` orqali tanaffus boshlanganda/tugaganda/kechiktirilganda Island’da xabar chiqadi.
- **Sozlamalar (`panels/Settings.qml`):** **Ko‘z himoyasi** bo‘limi (ON/OFF, jonli taymer va progress bar, `25/45/50/60/90` daqiqalik ish va `3/5/10` daqiqalik tanaffus tugmalari, ekranni qulflash opsiyasi, `Tanaffus` / `+5 daq` / `Qayta`).
- **Eski `bin/protect-eyes.sh`:** Zararsiz stub’ga almashtirildi; `install.sh` eski daemon va `~/.cache/protect-eyes` keshini tozalaydi.
