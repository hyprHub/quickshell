<div align="center">

[English](README.md) | **O‘zbekcha**

# HyprHub Shell

**Arch Linux + Hyprland uchun modulli, qurilmaga moslashadigan Quickshell ish stoli muhiti**

[![CI](https://github.com/hyprHub/quickshell/actions/workflows/ci.yml/badge.svg)](https://github.com/hyprHub/quickshell/actions/workflows/ci.yml)
![Version](https://img.shields.io/badge/version-4.1.31-7e9ec9)
![License](https://img.shields.io/badge/license-GPL--3.0-88b392)
![Platform](https://img.shields.io/badge/Arch_Linux-Hyprland-1793d1?logo=archlinux&logoColor=white)

[Ko‘rinish](#korinish) | [Imkoniyatlar](#imkoniyatlar) | [O‘rnatish](#ornatish) | [Tugmalar](#tugmalar) | [Qaytarish](#zaxira-va-qaytarish) | [Hissa qo‘shish](CONTRIBUTING.md)

</div>

---

## v4.1.31 yangiliklari

- **To'liq O'zbekcha / Inglizcha lokalizatsiya:** `I18n.formatDate()`, `weekdayShort()` va `monthLong()` qo'shildi; `DeskWeather`, `DeskClock`, `Modules`, `Greeting` va `LockFace` sanalari endi tanlangan tilga qarab avtomatik o'zgaradi.
- **Ob-havo holati tarjimasi (`services/Weather.qml`):** `Weather.label` orqali `overcast` kabi `wttr.in` holatlari o'zbekchaga (`to'liq bulutli`, `ochiq havo`, `yomg'ir`, `qor`) tarjima qilinadi.
- **Widget ko'rinish nomlari va Tizim markazi:** `FaceBadge.qml` dagi 67 ta `face.*` (`full` -> `to'liq`, `compact` -> `ixcham`) va `HubPanel.qml` dagi 16 ta `hub.*` kalit ikkala til fayliga ham qo'shildi.

## Avvalgi: v4.1.28

- **`services/Weather.qml`:** `wttr.in` so'rovidagi ikki marta `encodeURIComponent` xatosi tuzatildi va takrorlangan `glyph` mantiqi `glyphFor()` ga ulandi.
- **`desk/DeskFrame.qml`:** Sudrashni qo'yib yuborishda `fieldWidth`/`fieldHeight <= 0` himoyasi qo'shildi (`NaN`/`Infinity` koordinata saqlanishining oldi olindi).
- **`bin/hyprhub-doctor`:** 4 ta eski fayl yo'li hozirgi tuzilishga (`hyprland.lua`, `hardware.lua`, `shell.qml`, `lang/uz.json`) yangilandi.

## Avvalgi: v4.1.26

- **Tizim markazi va Tezkor boshqaruv ajratildi (`HubPanel.qml`):** Chapdagi **Tizim markazi** dan Wi-Fi, Bluetooth, Audio chiqish, Mikrofon, Ekran yozuvi, Ovoz va Yorqinlik slayderlari, Qidiruv hamda Batareya olib tashlandi (barchasi o‘ngdagi **Tezkor boshqaruv** da qoldi). Endi Tizim markazida CPU/GPU/RAM, Monitor menejeri va Quvvat profili bilan birga tezkor tema almashtirish (`Dusk Slate` / `Matte Graphite`), jonli sozlamalar tugmalari (Tungi o‘qish, Dock, Minimal rejim, Panel joyi, Sokin harakat, UI ovozlari) va barcha Sozlamalar bo‘limlariga bir bosishda o‘tish mavjud.

## Avvalgi: v4.1.25

- **`install.sh` muhim tuzatish:** `install_deps` (2/10 bosqich) avval faqat dry-run rejimida ishlab qolayotgan edi — endi haqiqiy o‘rnatishda ham to‘liq ishlaydi.
- **Oldindan `sudo -v` va xato qatorlari:** Fon rejimida paket o‘rnatishdan oldin `sudo` ruxsati tekshiriladi; xato yuz bersa `install.log` ning oxirgi 20 ta yangi qatori darhol ko‘rsatiladi.
- **`hyprhub-doctor --fix`:** Konfliktli notification daemonlar (`mako`, `dunst`, `swaync`), Qt/Quickshell versiya farqi, kutilmagan symlinklar va `CHECKSUMS.sha256` butunligini tekshiradi. `--fix` faqat konfliktli daemonlarni xavfsiz to‘xtatadi.
- **Keshlangan GitHub Releases tekshiruvi:** `scripts/update_check.py` endi HTTPS orqali `github.com/hyprHub/quickshell` yangi relizlarini 6 soatlik kesh, symlink himoyasi va `--force` bayrog‘i bilan tekshiradi.

## Ko‘rinish

<div align="center">

<img src="assets/desktop.png" width="100%" alt="Ish stoli">

<img src="assets/island.gif" width="480" alt="Dynamic Island"><br><sub>Dynamic Island</sub>

</div>

<table>
<tr>
<td align="center" width="50%"><img src="assets/wifi.gif" width="100%" alt="Wi-Fi paneli"><br><sub>Wi-Fi paneli</sub></td>
<td align="center" width="50%"><img src="assets/audio.gif" width="100%" alt="Audio paneli"><br><sub>Audio paneli</sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="assets/power-menu.gif" width="100%" alt="Quvvat menyusi"><br><sub>Quvvat menyusi</sub></td>
<td align="center" width="50%"><img src="assets/settings.gif" width="100%" alt="Sozlamalar"><br><sub>Sozlamalar</sub></td>
</tr>
<tr>
<td align="center" width="50%"><img src="assets/quick-control.png" width="100%" alt="Tezkor boshqaruv"><br><sub>Tezkor boshqaruv</sub></td>
<td align="center" width="50%"><img src="assets/system-center.png" width="100%" alt="Tizim markazi"><br><sub>Tizim markazi</sub></td>
</tr>
</table>

## Imkoniyatlar

| Modul | Tavsif |
|---|---|
| **Panellar va Dynamic Island** | Chap va o‘ng panellar, markaziy orol, tray menyulari, bildirishnomalar |
| **Apparat profili** | Laptop yoki desktop, batareya, backlight va GPU (Intel, AMD, NVIDIA, Hybrid) avtomatik aniqlanadi |
| **Qulf ekrani** | `hypridle` + `hyprlock`, ko‘rinish va vaqtlar `Settings` orqali sozlanadi |
| **Ko‘z himoyasi** | Tanaffus taymeri va tungi o‘qish rejimi |
| **Ekran va media** | Monitor menejeri, skrinshot, tizim ovozini yozish |
| **Temalar** | Dusk Slate (`native`) va Matte Graphite (`apple`), maxsus ikonlar va shriftlar |

## O‘rnatish

### 1. Paketlar

```bash
sudo pacman -S --needed hyprland hypridle hyprlock python rofi cliphist \
  wl-clipboard grim slurp libnotify pipewire wireplumber networkmanager \
  bluez bluez-utils qt6-5compat qt6-svg qt6-wayland qt6ct jq curl rsync \
  kitty thunar btop fastfetch wf-recorder
```

Quickshell va tungi rejim uchun:

```bash
paru -S --needed quickshell hyprsunset
```

Laptopda qo‘shimcha: `brightnessctl`.

### 2. HyprHub Shell

```bash
git clone https://github.com/hyprHub/quickshell.git
cd quickshell
bash install.sh --dry-run   # avval ko‘rib chiqing
bash install.sh
hyprhub-shell restart
```

> [!IMPORTANT]
> O‘rnatgich `~/.config/quickshell` va `~/.config/hypr/hyprland.lua` ni almashtiradi. Oldin to‘liq zaxira olinadi, lekin shaxsiy o‘zgarishlaringizni keyin qayta ko‘chirishingiz kerak bo‘ladi.

> [!NOTE]
> `~/.local/bin` `PATH` ichida ekanini tekshiring.

### O‘rnatgich parametrlari

| Parametr | Vazifasi |
|---|---|
| `--dry-run` | Hech narsani o‘zgartirmay qadamlarni ko‘rsatadi |
| `--backup-only` | Faqat zaxira oladi |
| `--skip-deps` | Paket qadamini o‘tkazib yuboradi |
| `--help` | Yordam |

Ranglarsiz chiqish: `NO_COLOR=1 bash install.sh`

## Tugmalar

| Tugma | Vazifasi |
|---|---|
| `SUPER + Return` | Terminal (`kitty`) |
| `SUPER + R` | Launcher (zaxira: Rofi) |
| `SUPER + Tab` | Overview |
| `SUPER + E` | Fayl menejeri (`thunar`) |
| `SUPER + V` | Clipboard tarixi |
| `SUPER + L` | Ekranni qulflash |
| `SUPER + Q` | Oynani yopish |
| `SUPER + W` | To‘liq ekran |
| `SUPER + P` | Suzuvchi oyna |
| `SUPER + J` | Split yo‘nalishi |
| `SUPER + M` | Hyprland’dan chiqish |
| `SUPER + B` | Wallpaper (`waypaper`) |
| `SUPER + F` / `SUPER + T` | Firefox / Telegram |
| `ALT + C` | VS Code |
| `ALT + N` | Tungi o‘qish rejimi |
| `ALT + S` yoki `Print` | Hudud skrinshoti |
| `SHIFT + Print` | To‘liq ekran skrinshoti |
| `SUPER + strelkalar` | Fokusni ko‘chirish |
| `SUPER + SHIFT + strelkalar` | Oynani ko‘chirish |
| `SUPER + S` | Maxsus workspace |

Skrinshotlar `~/Pictures/Screenshots` ichiga saqlanadi va clipboard’ga nusxalanadi.

> `firefox`, `Telegram`, `code` va `waypaper` alohida o‘rnatiladi.

## Temalar

```bash
hyprhub-theme apply native   # Dusk Slate
hyprhub-theme apply apple    # Matte Graphite
```

## Zaxira va qaytarish

Har bir o‘rnatishda zaxira `~/.config/hyprhub-backups/backup-<YYYYMMDD-HHMMSS>/` ichida yaratiladi:

```bash
bash ~/.config/hyprhub-backups/backup-<sana>/restore.sh
hyprhub-shell restart
```

## Tuzilishi

```text
.
├── .github/workflows/   # CI
├── hyprland/            # hyprland.lua, hypridle.conf, hyprlock.conf
├── quickshell/          # QML shell, skriptlar, bin, assets
├── rofi/                # Temalar va clipboard-menu
├── themes/              # native, apple, ikonlar
└── install.sh           # Zaxira va o‘rnatish
```

## Muammolarni hal qilish

| Muammo | Yechim |
|---|---|
| `hyprhub-shell: command not found` | `~/.local/bin` ni `PATH` ga qo‘shing |
| Shell ochilmayapti | `qs -p ~/.config/quickshell` bilan xatoni ko‘ring |
| O‘rnatishda xato | `~/.local/state/hyprhub-shell/install.log` ni tekshiring |
| Tizim yoki bildirishnoma konflikti | `hyprhub-doctor` (xavfsiz to‘xtatish uchun `hyprhub-doctor --fix`) |

## Ishlab chiqish

```bash
bash -n install.sh
find quickshell/scripts -name '*.py' -exec python3 -m py_compile {} +
(cd quickshell && sha256sum -c --quiet CHECKSUMS.sha256)
```

Qoidalar: [CONTRIBUTING.md](CONTRIBUTING.md)

## Litsenziya

[GPL-3.0](LICENSE). Uchinchi tomon shriftlari (SIL OFL) va ikonlari (ISC) haqida: [NOTICE.md](NOTICE.md)
