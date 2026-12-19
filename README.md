# HyprHub Shell

Arch Linux va Hyprland uchun modulli, apparatga avtonom moslashadigan Quickshell ish stoli muhiti.

Repozitoriy: `https://github.com/hyprHub/quickshell.git`
Versiya: `v4.0.1`
Litsenziya: `GPL-3.0` (`LICENSE` fayliga qarang)

## Asosiy imkoniyatlar

- **Avtonom Laptop va Desktop PC aniqlagichi (`scripts/hw_profile.py`)**: o‘rnatish vaqtida batareya, ekran yorug‘ligi (`backlight`) va GPU turini (Intel, AMD, NVIDIA/RTX, Hybrid) avtomatik aniqlab, `~/.config/hypr/hyprhub/hardware.lua` faylini yaratadi.
- **Silliq boshqaruv va Dynamic Island**: chap va o‘ng panellar, `QsMenuOpener` asosidagi haqiqiy tray menyulari, HDMI/Display menejeri (`Monitor` bo‘limi), tizim ovozini yozib olish (`recorder.py`).
- **Avto-qulf va `hyprlock` (`scripts/lock_config.py`, `services/LockConfig.qml`)**: 5 daqiqa harakatsizlikda qulflash, 6 daqiqada `DPMS off`, uyg‘onganda va uxlashdan oldin qulfni saqlash, hamda `Settings` ichida to‘liq ko‘rinish va vaqt sozlamalari.
- **Ko‘z himoyasi (`services/EyeCare.qml`, `overlays/EyeCareOverlay.qml`)**: Quickshell ichiga integratsiya qilingan tanaffus taymeri (uxlashdan keyingi vaqt sakrashidan himoyalangan), Dynamic Island xabarlari va `Settings` boshqaruvi.
- **Tungi o‘qish rejimi (`services/NightRead.qml`)**: `wlsunset`/`hyprsunset` va QML fallback bilan 2200K–5500K oralig‘i.
- **Kursor tuzatishi (`scripts/cursor_theme.py`)**: XCursor va Hyprcursor mavzularini farqlaydi, `HYPRCURSOR_THEME` ni faqat `manifest.hl` mavjud bo‘lganda o‘rnatadi, GTK 3/4, Qt, XWayland va DBus ga qo‘llaydi.
- **Tezkor ishga tushirish va bufer**: `Win + R` (Quickshell Launcher, Rofi zaxirasi bilan), `Win + V` (Rofi clipboard menyusi), `Win + Tab` (Overview), `Alt + S` (to‘g‘ridan-to‘g‘ri skrinshot, nusxa olish va xabarnoma).

## O‘rnatish

```bash
git clone https://github.com/hyprHub/quickshell.git
cd quickshell
bash install.sh
hyprhub-shell restart
```

`install.sh` hech narsani o‘chirib yubormaydi: avval `~/.config/hyprhub-backups/backup-<sana>/` papkasiga to‘liq zaxira oladi, symlinklarni rad etadi, mavjud `lock-config.json` va `hyprhub-cursor.json` sozlamalaringizni saqlaydi, hamda oxirida aniq **rollback** buyrug‘ini ko‘rsatadi.

## Tuzilishi

```text
quickshell/
├── .github/workflows/ci.yml   # Avtomatik tekshiruv (CI)
├── hyprland/
│   ├── hyprland.lua           # Apparatga bog'liq bo'lmagan Hyprland Lua config
│   ├── hypridle.conf          # Standart avto-qulf qoidalari
│   └── hyprlock.conf          # HyprHub dizayniga mos qulf ekrani
├── rofi/                      # Rofi temalari va clipboard-menu
├── quickshell/                # Quickshell (QML, Python, Bash, shriftlar, ikonlar)
├── install.sh                 # Avtonom zaxira va o'rnatish skripti
├── CONTRIBUTING.md
├── LICENSE
└── NOTICE.md
```

## Asosiy tugmalar

| Tugma | Vazifasi |
|---|---|
| `SUPER + Return` | Terminal (`kitty`) |
| `SUPER + R` | Launcher (Rofi zaxirasi bilan) |
| `SUPER + TAB` | Overview (oynalar ko‘rinishi) |
| `SUPER + V` | Clipboard tarixi (Rofi) |
| `SUPER + L` | Ekranni qulflash (`hyprhub-lock`) |
| `ALT + N` | Tungi o‘qish rejimi |
| `ALT + S` | Hudud skrinshoti (nusxa va xabarnoma) |

## Talab qilinadigan va ixtiyoriy paketlar

- Asosiy: `hyprland`, `quickshell`, `python`, `hypridle`, `hyprlock`
- Ixtiyoriy: `rofi`, `cliphist`, `wl-clipboard`, `grim`, `slurp`, `brightnessctl`, `wlsunset` yoki `hyprsunset`
- GPU bo‘yicha (faqat tavsiya): Intel (`intel-media-driver`), AMD (`libva-mesa-driver`), NVIDIA/RTX (`nvidia-utils`, `libva-nvidia-driver`)

## Tekshiruv (CI)

```bash
bash -n install.sh
find quickshell/scripts -name '*.py' -exec python3 -m py_compile {} +
(cd quickshell && sha256sum -c --quiet CHECKSUMS.sha256)
```

## Litsenziya

Loyiha **GPL-3.0** litsenziyasi ostida tarqatiladi. Uchinchi tomon shriftlari (SIL OFL) va ikonkalar (ISC) litsenziyalari `NOTICE.md` hamda `quickshell/assets/fonts/` ichida saqlangan.
