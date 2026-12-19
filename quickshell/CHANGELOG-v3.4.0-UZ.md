# HyprHub Complete v3.4.0 — O‘zgarishlar

- **Chap panelda HDMI / Monitor boshqaruvi (`services/Displays.qml`, `panels/HubPanel.qml`):**
  - `hyprctl monitors all -j` orqali ulangan barcha monitorlarni (`eDP-1`, `HDMI-A-1` va boshqalar) real vaqtda aniqlaydi.
  - 4 ta tezkor rejim: **Kengaytirish**, **Nusxa (Mirror)**, **Faqat ichki**, **Faqat HDMI**.
  - Har bir monitor uchun alohida **ON/OFF** tugmasi (oxirgi faol monitorni o‘chirishdan himoya bilan) va **masshtab (Scale)** tanlovi (`1×`, `1.25×`, `1.5×`, `2×`).
  - Quickshell’ning o‘z `HubPanel` dizayn uslubida tayyorlangan.
