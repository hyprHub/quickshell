#!/usr/bin/env bash
set -euo pipefail

# HyprHub Complete v4.0.0 autonomous installer (Laptop & Desktop PC adaptive)
# Repository: https://github.com/hyprHub/quickshell.git
# 1. Backs up existing Quickshell, Hyprland (lua/hypridle/hyprlock/hardware), Rofi, and ~/.local/bin files
# 2. Auto-detects form factor (laptop/desktop) and GPU (Intel/AMD/NVIDIA-RTX/Hybrid)
# 3. Installs quickshell/, hyprland/, rofi/, and HyprHub fonts cleanly
# 4. Preserves existing lock-config.json & hyprhub-cursor.json on upgrades
# 5. Verifies checksums, restarts hypridle safely, and prints exact rollback instructions

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="${HOME}/.config/hyprhub-backups"
BACKUP_DIR="${BACKUP_ROOT}/backup-${STAMP}"

QS_SRC="${SCRIPT_DIR}/quickshell"
HYPR_SRC_DIR="${SCRIPT_DIR}/hyprland"
HYPR_SRC="${HYPR_SRC_DIR}/hyprland.lua"
HYPRIDLE_SRC="${HYPR_SRC_DIR}/hypridle.conf"
HYPRLOCK_SRC="${HYPR_SRC_DIR}/hyprlock.conf"
ROFI_THEMES_SRC="${SCRIPT_DIR}/rofi/themes"
ROFI_BIN_SRC="${SCRIPT_DIR}/rofi/bin/clipboard-menu"

QS_DST="${HOME}/.config/quickshell"
HYPR_DST="${HOME}/.config/hypr/hyprland.lua"
HYPRIDLE_DST="${HOME}/.config/hypr/hypridle.conf"
HYPRLOCK_DST="${HOME}/.config/hypr/hyprlock.conf"
HYPR_HW_DST="${HOME}/.config/hypr/hyprhub/hardware.lua"
HW_JSON_DST="${HOME}/.config/hyprhub/hardware.json"
ROFI_THEMES_DST="${HOME}/.config/rofi/themes"
BIN_DST="${HOME}/.local/bin"
FONTS_DST="${HOME}/.local/share/fonts/hyprhub"

log()  { printf '[HyprHub] %s\n' "$*"; }
warn() { printf '[Diqqat]  %s\n' "$*" >&2; }
die()  { printf '[Xato]    %s\n' "$*" >&2; exit 1; }

# 0. Sanity checks on source bundle
[ -d "$QS_SRC" ] || die "quickshell/ papkasi topilmadi: $QS_SRC"
[ -f "$HYPR_SRC" ] || die "hyprland/hyprland.lua topilmadi: $HYPR_SRC"
[ -f "$HYPRIDLE_SRC" ] || die "hyprland/hypridle.conf topilmadi: $HYPRIDLE_SRC"
[ -f "$HYPRLOCK_SRC" ] || die "hyprland/hyprlock.conf topilmadi: $HYPRLOCK_SRC"
[ -d "$ROFI_THEMES_SRC" ] || die "rofi/themes/ papkasi topilmadi: $ROFI_THEMES_SRC"
[ -f "$ROFI_BIN_SRC" ] || die "rofi/bin/clipboard-menu topilmadi: $ROFI_BIN_SRC"

# Refuse symlinks on direct file destinations to avoid overwriting unintended targets
for target in \
    "$HYPR_DST" "$HYPRIDLE_DST" "$HYPRLOCK_DST" "$HYPR_HW_DST" "$HW_JSON_DST" \
    "${BIN_DST}/clipboard-menu" \
    "${ROFI_THEMES_DST}/grid.rasi" "${ROFI_THEMES_DST}/clipboard.rasi"; do
    if [ -L "$target" ]; then
        die "Maqsad fayl symlink ekan, xavfsizlik uchun to'xtatildi: $target"
    fi
done

# 1. Full backup BEFORE modifying anything
log "Backup yaratilmoqda: $BACKUP_DIR"
mkdir -p "$BACKUP_DIR/config" "$BACKUP_DIR/bin" "$BACKUP_DIR/rofi-themes"

if [ -e "$QS_DST" ] || [ -L "$QS_DST" ]; then
    cp -a "$QS_DST" "$BACKUP_DIR/config/quickshell"
    log "  Backup: ~/.config/quickshell"
fi

for pair in \
    "${HYPR_DST}:hyprland.lua" \
    "${HYPRIDLE_DST}:hypridle.conf" \
    "${HYPRLOCK_DST}:hyprlock.conf" \
    "${HYPR_HW_DST}:hardware.lua" \
    "${HW_JSON_DST}:hardware.json"; do
    src_file="${pair%%:*}"
    bak_name="${pair##*:}"
    if [ -e "$src_file" ]; then
        cp -a "$src_file" "$BACKUP_DIR/config/${bak_name}"
        log "  Backup: $src_file"
    fi
done

for rf in grid.rasi clipboard.rasi; do
    if [ -e "${ROFI_THEMES_DST}/${rf}" ]; then
        cp -a "${ROFI_THEMES_DST}/${rf}" "$BACKUP_DIR/rofi-themes/${rf}"
        log "  Backup: ~/.config/rofi/themes/${rf}"
    fi
done

if [ -e "${BIN_DST}/clipboard-menu" ]; then
    cp -a "${BIN_DST}/clipboard-menu" "$BACKUP_DIR/bin/clipboard-menu"
    log "  Backup: ~/.local/bin/clipboard-menu"
fi

if [ -d "${QS_SRC}/bin" ]; then
    for bf in "${QS_SRC}/bin"/*; do
        [ -f "$bf" ] || continue
        name="$(basename "$bf")"
        if [ -e "${BIN_DST}/${name}" ]; then
            cp -a "${BIN_DST}/${name}" "$BACKUP_DIR/bin/${name}"
            log "  Backup: ~/.local/bin/${name}"
        fi
    done
fi

# 2. Ensure target directories exist
mkdir -p "${HOME}/.config" "$(dirname "$HYPR_DST")" "$(dirname "$HYPR_HW_DST")" "$(dirname "$HW_JSON_DST")" \
         "$ROFI_THEMES_DST" "$BIN_DST" "$FONTS_DST"

# 3. Install Quickshell
log "Quickshell o'rnatilmoqda -> $QS_DST"
if [ -L "$QS_DST" ]; then
    rm -f "$QS_DST"
elif [ -d "$QS_DST" ]; then
    rm -rf "$QS_DST"
fi
cp -a "$QS_SRC" "$QS_DST"

# Make shell scripts & bin tools executable
find "$QS_DST" -type f -name '*.sh' -exec chmod +x {} +
if [ -d "${QS_DST}/bin" ]; then
    find "${QS_DST}/bin" -type f -exec chmod +x {} +
    for bf in "${QS_DST}/bin"/*; do
        [ -f "$bf" ] || continue
        name="$(basename "$bf")"
        if [ -L "${BIN_DST}/${name}" ]; then
            warn "Symlink o'tkazib yuborildi: ${BIN_DST}/${name}"
            continue
        fi
        install -m 0755 "$bf" "${BIN_DST}/${name}"
    done
    log "  Skriptlar o'rnatildi -> ~/.local/bin/"
fi

# Stop legacy protect-eyes.sh loop and remove stale cache (replaced by native EyeCare in v3.7.0)
if command -v pkill >/dev/null 2>&1; then
    pkill -f 'protect-eyes\.sh' >/dev/null 2>&1 || true
fi
rm -rf "${HOME}/.cache/protect-eyes"

# 4. Auto-detect hardware (Laptop vs Desktop PC, Intel/AMD/NVIDIA-RTX/Hybrid)
HW_FORM="laptop"
HW_GPU="generic"
HW_HAS_BAT="true"
HW_HAS_BL="true"
HW_REC=""
if command -v python3 >/dev/null 2>&1 && [ -f "${QS_DST}/scripts/hw_profile.py" ]; then
    log "Qurilma va GPU aniqlanmoqda..."
    HW_JSON="$(python3 "${QS_DST}/scripts/hw_profile.py" apply 2>/dev/null || true)"
    if [ -n "$HW_JSON" ]; then
        read -r HW_FORM HW_GPU HW_HAS_BAT HW_HAS_BL HW_REC < <(python3 - "$HW_JSON" << 'PY' 2>/dev/null || echo "laptop generic true true "
import json, sys
d = json.loads(sys.argv[1])
p = d.get("profile", {})
print(
    p.get("formFactor", "laptop"),
    p.get("gpuProfile", "generic"),
    "true" if p.get("hasBattery") else "false",
    "true" if p.get("hasBacklight") else "false",
    ",".join(d.get("recommended", [])),
)
PY
)
        log "  Qurilma turi: ${HW_FORM}"
        log "  GPU profili:  ${HW_GPU}"
        log "  Batareya:     ${HW_HAS_BAT}"
        log "  Backlight:    ${HW_HAS_BL}"
        log "  Yaratildi:    ${HYPR_HW_DST}"
        if [ -n "$HW_REC" ]; then
            log "  Tavsiya etiladigan GPU/qurilma paketlari (ixtiyoriy): ${HW_REC//,/ }"
        fi
    fi
fi

# 5. Install HyprHub fonts for fontconfig consumers (hyprlock, etc.)
if [ -d "${QS_DST}/assets/fonts" ]; then
    cp -f "${QS_DST}/assets/fonts/"HyprHub*.ttf "$FONTS_DST/" 2>/dev/null || true
    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f "$FONTS_DST" >/dev/null 2>&1 || true
    fi
    log "HyprHub shriftlari o'rnatildi -> $FONTS_DST"
fi

# 6. Install Hyprland, hypridle, and hyprlock configs (adaptive for Desktop vs Laptop)
log "Hyprland configlari o'rnatilmoqda -> $(dirname "$HYPR_DST")"
install -m 0644 "$HYPR_SRC" "$HYPR_DST"

if [ -f "${HOME}/.config/hyprhub/lock-config.json" ] && command -v python3 >/dev/null 2>&1 && [ -f "${QS_DST}/scripts/lock_config.py" ]; then
    log "Mavjud lock-config.json asosida hypridle/hyprlock yangilanmoqda..."
    python3 "${QS_DST}/scripts/lock_config.py" render --no-restart >/dev/null
elif [ "$HW_FORM" = "desktop" ] && command -v python3 >/dev/null 2>&1 && [ -f "${QS_DST}/scripts/lock_config.py" ]; then
    log "Desktop PC aniqlandi: batareya va dim boshlang'ichda o'chirildi (Settings dan o'zgartirish mumkin)."
    python3 "${QS_DST}/scripts/lock_config.py" apply-json '{"dimEnabled":false,"showBattery":false}' --no-restart >/dev/null
else
    install -m 0644 "$HYPRIDLE_SRC" "$HYPRIDLE_DST"
    install -m 0644 "$HYPRLOCK_SRC" "$HYPRLOCK_DST"
fi

# 7. Install Rofi themes & clipboard-menu
log "Rofi temalari (Win+R zaxira, Win+V) o'rnatilmoqda -> $ROFI_THEMES_DST"
install -m 0644 "${ROFI_THEMES_SRC}/grid.rasi" "${ROFI_THEMES_DST}/grid.rasi"
install -m 0644 "${ROFI_THEMES_SRC}/clipboard.rasi" "${ROFI_THEMES_DST}/clipboard.rasi"
install -m 0755 "$ROFI_BIN_SRC" "${BIN_DST}/clipboard-menu"

# 8. Verify checksums if available
if command -v sha256sum >/dev/null 2>&1 && [ -f "${QS_DST}/CHECKSUMS.sha256" ]; then
    log "CHECKSUMS.sha256 tekshirilmoqda..."
    if (cd "$QS_DST" && sha256sum -c --quiet CHECKSUMS.sha256); then
        log "  Barcha fayllar butunligi tasdiqlandi."
    else
        warn "Ba'zi fayllar checksum dan o'tmadi (chmod yoki mahalliy o'zgarishlar sabab bo'lishi mumkin)."
    fi
fi

# 9. Check optional runtime tools (informational only; never installs packages)
for tool in qs hyprctl hypridle hyprlock rofi cliphist wl-copy grim slurp pactl; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        warn "Topilmadi (ixtiyoriy/tavsiyaviy): $tool"
    fi
done
if [ "$HW_HAS_BL" = "true" ] && ! command -v brightnessctl >/dev/null 2>&1; then
    warn "Topilmadi (laptop yorug'ligi uchun tavsiyaviy): brightnessctl"
fi
if ! command -v hyprsunset >/dev/null 2>&1 && ! command -v wlsunset >/dev/null 2>&1; then
    warn "Tungi o'qish rejimi uchun QML fallback ishlaydi (gamma uchun ixtiyoriy: hyprsunset)"
fi

# 10. Safe reload for live Hyprland session
if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    log "Hyprland qayta yuklanmoqda..."
    hyprctl reload >/dev/null 2>&1 || warn "hyprctl reload xato berdi, o'zingiz tekshiring."
    if command -v hypridle >/dev/null 2>&1; then
        log "hypridle qayta ishga tushirilmoqda..."
        pkill -xu "$(id -u)" hypridle >/dev/null 2>&1 || true
        nohup hypridle >/dev/null 2>&1 &
    fi
fi

log "TAYYOR! (v4.0.0 — ${HW_FORM}, GPU: ${HW_GPU})"
printf '\nBackup joylashuvi:\n  %s\n\n' "$BACKUP_DIR"
printf 'Qaytarib olish (rollback) buyrug'\''i:\n'
printf '  rm -rf ~/.config/quickshell && cp -a "%s/config/quickshell" ~/.config/quickshell\n' "$BACKUP_DIR"
printf '  [ -f "%s/config/hyprland.lua" ] && cp -a "%s/config/hyprland.lua" ~/.config/hypr/hyprland.lua\n' "$BACKUP_DIR" "$BACKUP_DIR"
printf '  [ -f "%s/config/hypridle.conf" ] && cp -a "%s/config/hypridle.conf" ~/.config/hypr/hypridle.conf\n' "$BACKUP_DIR" "$BACKUP_DIR"
printf '  [ -f "%s/config/hyprlock.conf" ] && cp -a "%s/config/hyprlock.conf" ~/.config/hypr/hyprlock.conf\n' "$BACKUP_DIR" "$BACKUP_DIR"
printf '  [ -f "%s/config/hardware.lua" ] && cp -a "%s/config/hardware.lua" ~/.config/hypr/hyprhub/hardware.lua\n' "$BACKUP_DIR" "$BACKUP_DIR"
printf '  [ -d "%s/rofi-themes" ] && cp -a "%s/rofi-themes"/. ~/.config/rofi/themes/\n' "$BACKUP_DIR" "$BACKUP_DIR"
printf '  [ -d "%s/bin" ] && cp -a "%s/bin"/. ~/.local/bin/\n\n' "$BACKUP_DIR" "$BACKUP_DIR"
printf 'Quickshell'\''ni qayta ishga tushirish:\n  hyprhub-shell restart\n'
