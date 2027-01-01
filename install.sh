#!/usr/bin/env bash
set -euo pipefail

# HyprHub Shell v4.1.28 installer
# Repository: https://github.com/hyprHub/quickshell.git
#
# Usage:
#   ./install.sh              Full backup, then install and reload
#   ./install.sh --backup-only  Create a complete snapshot and exit
#   ./install.sh --dry-run    Preview backup and install steps safely
#   ./install.sh --help       Show usage information
#
# Rollback:
#   Every run writes an executable restore.sh inside:
#     ~/.config/hyprhub-backups/backup-<YYYYMMDD-HHMMSS>/restore.sh

readonly VERSION="4.1.28"
readonly REPO_URL="https://github.com/hyprHub/quickshell"
readonly TOTAL_STEPS=10

DRY_RUN=false
BACKUP_ONLY=false
SKIP_DEPS=false

for arg in "$@"; do
    case "$arg" in
        --dry-run)      DRY_RUN=true ;;
        --backup-only)  BACKUP_ONLY=true ;;
        --skip-deps)    SKIP_DEPS=true ;;
        -h|--help)
            cat <<EOF
HyprHub Shell v${VERSION} o'rnatgich

Foydalanish:
  ./install.sh                To'liq backup yaratib, barcha komponentlarni o'rnatish
  ./install.sh --backup-only  Faqat hozirgi konfiguratsiyadan to'liq backup olish
  ./install.sh --dry-run      Hech narsa o'zgartirmasdan qadamlarni ko'rish
  ./install.sh --skip-deps    Paket o'rnatish qadamini o'tkazib yuborish
  ./install.sh --help         Yordam oynasini ko'rsatish

Ranglarni o'chirish: NO_COLOR=1 ./install.sh
EOF
            exit 0
            ;;
        *)
            printf 'Noma'\''lum parametr: %s (--help ni ko'\''ring)\n' "$arg" >&2
            exit 2
            ;;
    esac
done

# ---------------------------------------------------------------------------
# Terminal design tokens (calm Dusk Slate palette, NO_COLOR & non-TTY safe)
# ---------------------------------------------------------------------------
setup_colors() {
    C_RESET=""
    C_BOLD=""
    C_DIM=""
    C_FG=""
    C_MUTED=""
    C_ACCENT=""
    C_GOOD=""
    C_WARN=""
    C_BAD=""
    C_RULE=""

    if [ -n "${NO_COLOR:-}" ] || [ ! -t 1 ]; then
        return 0
    fi

    C_RESET=$'\033[0m'
    C_BOLD=$'\033[1m'
    C_DIM=$'\033[2m'

    if [[ "${COLORTERM:-}" == *truecolor* || "${COLORTERM:-}" == *24bit* ]]; then
        C_FG=$'\033[38;2;212;217;227m'     # #d4d9e3
        C_MUTED=$'\033[38;2;142;151;170m'  # #8e97aa
        C_ACCENT=$'\033[38;2;126;158;201m' # #7e9ec9
        C_GOOD=$'\033[38;2;136;179;146m'   # #88b392
        C_WARN=$'\033[38;2;207;178;132m'   # #cfb284
        C_BAD=$'\033[38;2;199;130;139m'    # #c7828b
        C_RULE=$'\033[38;2;48;55;70m'      # #303746
    else
        C_FG=$'\033[37m'
        C_MUTED=$'\033[90m'
        C_ACCENT=$'\033[34m'
        C_GOOD=$'\033[32m'
        C_WARN=$'\033[33m'
        C_BAD=$'\033[31m'
        C_RULE=$'\033[90m'
    fi
}

setup_colors

term_rule() {
    printf '%s%s%s\n' "$C_RULE" "------------------------------------------------------------" "$C_RESET"
}

banner() {
    local kind="$1"
    printf '\n%s' "$C_ACCENT"
    case "$kind" in
        installing)
            cat <<'ASCII'
 _____                      _ _ _                         
(_____)           _        | | (_)                        
   _   ____   ___| |_  ____| | |_ ____   ____             
  | | |  _ \ /___)  _)/ _  | | | |  _ \ / _  |            
 _| |_| | | |___ | |_( ( | | | | | | | ( ( | |   _ _ _    
(_____)_| |_(___/ \___)_||_|_|_|_|_| |_|\_|| |  (_|_|_)   
                                       (_____|            
ASCII
            ;;
        downloading)
            cat <<'ASCII'
 ______                       _                 _ _             
(______ \                    | |               | (_)            
 _     \ \ ___  _ _ _ ____   | | ___   ____  _ | |_ ____   ____ 
| |     | / _ \| | | |  _ \  | |/ _ \ / _  |/ || | |  _ \ / _  |
| |____/ / |_| | | | | | | | | | |_| ( ( | ( (_| | | | | ( ( | |   _ _ _
|_______/ \___/ \____|_| |_| |_|\___/ \_||_|\____|_|_| |_|\_|| |  (_|_|_)
                                                         (_____|
ASCII
            ;;
        backup)
            cat <<'ASCII'
 ______             _                    
(____  \           | |                   
 ____)  ) ____  ___| |  _ _   _ ____     
|  __  ( / _  |/ __) | / ) | | |  _ \    
| |__)  | ( | ( (__| |< (| |_| | | | |   _ _ _
|______/ \_||_|\___)_| \_)\____| ||_/   (_|_|_)
                               |_|       
ASCII
            ;;
        configuring)
            cat <<'ASCII'
  ______              ___ _                
 / _____)            / __(_)               
| /      ___  ____  | |___ _  ____  ____   
| |     / _ \|  _ \ |  _) | |/ _  |/ _  |  
| \____| |_| | | | || | | | ( ( | ( ( | |   _ _ _
 \______)___/|_| |_||_| |_|_|\_|| |\_|| |  (_|_|_)
                            (_____(_____|
ASCII
            ;;
        verifying)
            cat <<'ASCII'
 _    _              _  ___                 
| |  | |            (_)/ __)                
| |  | | ____  ____  _| |___ _   _          
 \ \/ / / _  )/ __)| |  __) | | |           
  \  / ( (/ /| |   | | |  | |_| |   _ _ _   
   \/   \____)_|   |_|_|   \__  |  (_|_|_)  
                          (____/            
ASCII
            ;;
        done)
            cat <<'ASCII'
 ______                   _ 
(______ \                | |
 _     \ \ ___  ____  ___| |
| |     | / _ \|  _ \/ _ )_|
| |____/ / |_| | | | ( (/ _ 
|_______/ \___/|_| |_|\__(_)
ASCII
            ;;
    esac
    printf '%s' "$C_RESET"
}

print_header() {
    printf '\n%s' "$C_ACCENT"
    cat <<'LOGO'
 ___  ___      ___    ___ ________  ________     
|\  \|\  \    |\  \  /  /|\   __  \|\   __  \    
\ \  \\\  \   \ \  \/  / | \  \|\  \ \  \|\  \   
 \ \   __  \   \ \    / / \ \   ____\ \   _  _\  
  \ \  \ \  \   \/  /  /   \ \  \___|\ \  \\  \| 
   \ \__\ \__\__/  / /      \ \__\    \ \__\\ _\ 
    \|__|\|__|\___/ /        \|__|     \|__|\|__|
             \|___|/                             
                                                 
                                                 
 ___  ___  ___  ___  ________                    
|\  \|\  \|\  \|\  \|\   __  \                   
\ \  \\\  \ \  \\\  \ \  \|\ /_                  
 \ \   __  \ \  \\\  \ \   __  \                 
  \ \  \ \  \ \  \\\  \ \  \|\  \                
   \ \__\ \__\ \_______\ \_______\               
    \|__|\|__|\|_______|\|_______|               
LOGO
    printf '%s' "$C_RESET"
    term_rule
    printf '  %s%sHyprHub Shell%s  %sv%s%s\n' "$C_BOLD" "$C_FG" "$C_RESET" "$C_ACCENT" "$VERSION" "$C_RESET"
    printf '  %s%s%s\n' "$C_MUTED" "$REPO_URL" "$C_RESET"
    if [ "$DRY_RUN" = true ]; then
        printf '  %sRejim: dry-run (tizimga hech qanday o'\''zgarish kiritilmaydi)%s\n' "$C_WARN" "$C_RESET"
    elif [ "$BACKUP_ONLY" = true ]; then
        printf '  %sRejim: backup-only (faqat to'\''liq zaxira nusxa olinadi)%s\n' "$C_ACCENT" "$C_RESET"
    elif [ "$SKIP_DEPS" = true ]; then
        printf '  %sRejim: skip-deps (paketlar o'\''rnatilmaydi)%s\n' "$C_MUTED" "$C_RESET"
    fi
    term_rule
    printf '\n'
}

draw_progress() {
    local cur="$1"
    local total="$2"
    local label="$3"
    local width=20
    local filled=$(( cur * width / total ))
    local empty=$(( width - filled ))
    local pct=$(( cur * 100 / total ))
    local bar_done bar_left
    bar_done="$(printf '%*s' "$filled" '' | tr ' ' '#')"
    bar_left="$(printf '%*s' "$empty" '' | tr ' ' '-')"
    local color="$C_ACCENT"
    if [ "$cur" -eq "$total" ]; then
        color="$C_GOOD"
    fi
    printf '\n%s[%s%s%s%s]%s %s%3d%%%s %s(%d/%d)%s  %s%s%s\n' \
        "$C_RULE" "$color" "$bar_done" "$C_RULE" "$bar_left" "$C_RESET" \
        "$C_BOLD$color" "$pct" "$C_RESET" \
        "$C_MUTED" "$cur" "$total" "$C_RESET" \
        "$C_BOLD$C_FG" "$label" "$C_RESET"
}

step() {
    local idx="$1"
    shift
    draw_progress "$idx" "$TOTAL_STEPS" "$*"
}

ok()   { printf '  %sok%s    %s\n' "$C_GOOD" "$C_RESET" "$*"; }
info() { printf '  %s->%s    %s%s%s\n' "$C_MUTED" "$C_RESET" "$C_FG" "$*" "$C_RESET"; }
kv()   { printf '        %s%-16s%s %s%s%s\n' "$C_MUTED" "$1" "$C_RESET" "$C_FG" "$2" "$C_RESET"; }
warn() { printf '  %swarn%s  %s%s%s\n' "$C_WARN" "$C_RESET" "$C_WARN" "$*" "$C_RESET" >&2; }
die()  { printf '\n  %serr%s   %s%s%s\n\n' "$C_BAD" "$C_RESET" "$C_BAD" "$*" "$C_RESET" >&2; exit 1; }

INSTALL_LOG="${XDG_STATE_HOME:-${HOME}/.local/state}/hyprhub-shell/install.log"
show_log_tail() {
    local start_line="${1:-0}"
    if [ -r "$INSTALL_LOG" ]; then
        printf '\n  %sOxirgi xato qatorlari (%s):%s\n' "$C_WARN" "$INSTALL_LOG" "$C_RESET" >&2
        tail -n "+$((start_line + 1))" "$INSTALL_LOG" 2>/dev/null | tail -n 20 | sed 's/^/    /' >&2 || true
        printf '\n' >&2
    fi
}

run_quiet() {
    mkdir -p "$(dirname "$INSTALL_LOG")" 2>/dev/null || true
    local start_line=0
    if [ -f "$INSTALL_LOG" ]; then
        start_line="$(wc -l < "$INSTALL_LOG" 2>/dev/null || echo 0)"
    fi
    if [ ! -t 1 ] || [ -n "${NO_COLOR:-}" ]; then
        if "$@" >>"$INSTALL_LOG" 2>&1; then
            return 0
        fi
        show_log_tail "$start_line"
        return 1
    fi
    local frames=('|' '/' '-' '\')
    local i=0
    "$@" >>"$INSTALL_LOG" 2>&1 &
    local pid=$!
    while kill -0 "$pid" 2>/dev/null; do
        printf '\r  %s[%s]%s %sishlanmoqda...%s' "$C_ACCENT" "${frames[i]}" "$C_RESET" "$C_MUTED" "$C_RESET"
        i=$(( (i + 1) % 4 ))
        sleep 0.12
    done
    local rc=0
    wait "$pid" || rc=$?
    printf '\r\033[K'
    if [ "$rc" -ne 0 ]; then
        show_log_tail "$start_line"
    fi
    return "$rc"
}

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="${HOME}/.config/hyprhub-backups"
BACKUP_DIR="${BACKUP_ROOT}/backup-${STAMP}"

XDG_CFG="${XDG_CONFIG_HOME:-${HOME}/.config}"
XDG_DAT="${XDG_DATA_HOME:-${HOME}/.local/share}"

QS_SRC="${SCRIPT_DIR}/quickshell"
HYPR_SRC_DIR="${SCRIPT_DIR}/hyprland"
HYPR_SRC="${HYPR_SRC_DIR}/hyprland.lua"
HYPRIDLE_SRC="${HYPR_SRC_DIR}/hypridle.conf"
HYPRLOCK_SRC="${HYPR_SRC_DIR}/hyprlock.conf"
ROFI_THEMES_SRC="${SCRIPT_DIR}/rofi/themes"
ROFI_BIN_SRC="${SCRIPT_DIR}/rofi/bin/clipboard-menu"
THEMES_SRC="${SCRIPT_DIR}/themes"

QS_DST="${XDG_CFG}/quickshell"
HYPRHUB_CFG_DST="${XDG_CFG}/hyprhub"
HYPR_DST="${XDG_CFG}/hypr/hyprland.lua"
HYPRIDLE_DST="${XDG_CFG}/hypr/hypridle.conf"
HYPRLOCK_DST="${XDG_CFG}/hypr/hyprlock.conf"
HYPR_HW_DST="${XDG_CFG}/hypr/hyprhub/hardware.lua"
HW_JSON_DST="${HYPRHUB_CFG_DST}/hardware.json"
ROFI_THEMES_DST="${XDG_CFG}/rofi/themes"
BIN_DST="${HOME}/.local/bin"
FONTS_DST="${XDG_DAT}/fonts/hyprhub"
THEMES_DST="${XDG_DAT}/hyprhub-themes"
ICONS_DST="${XDG_DAT}/icons"

# Backup tracking
BACKUP_ITEMS=()
BACKUP_COUNT=0

backup_entry() {
    # Usage: backup_entry <source_abs_path> <relative_dest_inside_backup>
    local src="$1"
    local rel="$2"
    local dst="${BACKUP_DIR}/${rel}"

    if [ ! -e "$src" ] && [ ! -L "$src" ]; then
        return 0
    fi

    BACKUP_ITEMS+=("${rel}|${src}")
    BACKUP_COUNT=$((BACKUP_COUNT + 1))

    if [ "$DRY_RUN" = true ]; then
        info "backup (reja): ${src}"
        return 0
    fi

    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
}

write_restore_script() {
    local restore_file="${BACKUP_DIR}/restore.sh"
    local manifest_file="${BACKUP_DIR}/manifest.txt"

    {
        printf 'HyprHub Shell Backup Manifest\n'
        printf 'Version: %s\n' "$VERSION"
        printf 'Created: %s\n' "$(date -Iseconds)"
        printf 'Backup:  %s\n' "$BACKUP_DIR"
        printf 'Items:   %d\n\n' "$BACKUP_COUNT"
        local entry rel orig
        for entry in "${BACKUP_ITEMS[@]}"; do
            rel="${entry%%|*}"
            orig="${entry#*|}"
            printf '%s -> %s\n' "$rel" "$orig"
        done
    } > "$manifest_file"

    cat > "$restore_file" <<'RESTORE_HEAD'
#!/usr/bin/env bash
set -euo pipefail

# Restores the exact snapshot captured before HyprHub installation.
BACKUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

restore_item() {
    local rel="$1"
    local dst="$2"
    local src="${BACKUP_DIR}/${rel}"

    if [ ! -e "$src" ] && [ ! -L "$src" ]; then
        return 0
    fi

    mkdir -p "$(dirname "$dst")"

    if [ -L "$dst" ]; then
        rm -f "$dst"
    elif [ -d "$src" ] && [ ! -L "$src" ] && [ -d "$dst" ]; then
        rm -rf "$dst"
    elif [ -e "$dst" ]; then
        rm -f "$dst"
    fi

    cp -a "$src" "$dst"
    printf '  ok    %s\n' "$dst"
}

printf 'HyprHub backup qaytarilmoqda: %s\n\n' "$BACKUP_DIR"
RESTORE_HEAD

    local entry rel orig
    for entry in "${BACKUP_ITEMS[@]}"; do
        rel="${entry%%|*}"
        orig="${entry#*|}"
        printf 'restore_item %q %q\n' "$rel" "$orig" >> "$restore_file"
    done

    cat >> "$restore_file" <<'RESTORE_TAIL'

if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f >/dev/null 2>&1 || true
fi
if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    hyprctl reload >/dev/null 2>&1 || true
fi

printf '\nBackup to'\''liq qaytarildi. Shell'\''ni qayta ishga tushirish:\n  hyprhub-shell restart\n'
RESTORE_TAIL

    chmod +x "$restore_file"
}

# ---------------------------------------------------------------------------
# Start
# ---------------------------------------------------------------------------
print_header

# Source bundle sanity checks (skipped only when --backup-only)
if [ "$BACKUP_ONLY" = false ]; then
    [ -d "$QS_SRC" ] || die "quickshell/ papkasi topilmadi: $QS_SRC"
    [ -f "$HYPR_SRC" ] || die "hyprland/hyprland.lua topilmadi: $HYPR_SRC"
    [ -f "$HYPRIDLE_SRC" ] || die "hyprland/hypridle.conf topilmadi: $HYPRIDLE_SRC"
    [ -f "$HYPRLOCK_SRC" ] || die "hyprland/hyprlock.conf topilmadi: $HYPRLOCK_SRC"
    [ -d "$ROFI_THEMES_SRC" ] || die "rofi/themes/ papkasi topilmadi: $ROFI_THEMES_SRC"
    [ -f "$ROFI_BIN_SRC" ] || die "rofi/bin/clipboard-menu topilmadi: $ROFI_BIN_SRC"

    # Refuse symlinks on direct file destinations to prevent unintended overwrites
    for target in \
        "$HYPR_DST" "$HYPRIDLE_DST" "$HYPRLOCK_DST" "$HYPR_HW_DST" "$HW_JSON_DST" \
        "${BIN_DST}/clipboard-menu" \
        "${ROFI_THEMES_DST}/grid.rasi" "${ROFI_THEMES_DST}/clipboard.rasi"; do
        if [ -L "$target" ]; then
            die "Maqsad fayl symlink ekan, xavfsizlik uchun to'xtatildi: $target"
        fi
    done
fi

# ---------------------------------------------------------------------------
# 1. Full pre-change backup
# ---------------------------------------------------------------------------
step 1 "Eski konfiguratsiyadan to'liq backup olinmoqda"

if [ "$DRY_RUN" = false ]; then
    mkdir -p "$BACKUP_DIR"
fi

# Core shell and HyprHub state
backup_entry "$QS_DST" "config/quickshell"
backup_entry "$HYPRHUB_CFG_DST" "config/hyprhub"

# Hyprland configs
backup_entry "$HYPR_DST" "config/hypr/hyprland.lua"
backup_entry "$HYPRIDLE_DST" "config/hypr/hypridle.conf"
backup_entry "$HYPRLOCK_DST" "config/hypr/hyprlock.conf"
backup_entry "$HYPR_HW_DST" "config/hypr/hyprhub/hardware.lua"

# Rofi configs
backup_entry "${ROFI_THEMES_DST}/grid.rasi" "config/rofi/themes/grid.rasi"
backup_entry "${ROFI_THEMES_DST}/clipboard.rasi" "config/rofi/themes/clipboard.rasi"

# App configs touched by HyprHub themes (Kitty, GTK, btop, Fastfetch, Qt6ct)
backup_entry "${XDG_CFG}/kitty" "config/kitty"
backup_entry "${XDG_CFG}/gtk-3.0" "config/gtk-3.0"
backup_entry "${XDG_CFG}/gtk-4.0" "config/gtk-4.0"
backup_entry "${XDG_CFG}/btop/themes" "config/btop/themes"
backup_entry "${XDG_CFG}/fastfetch" "config/fastfetch"
backup_entry "${XDG_CFG}/qt6ct" "config/qt6ct"

# Fonts, theme suite, and custom icon packs
backup_entry "$FONTS_DST" "data/fonts/hyprhub"
backup_entry "$THEMES_DST" "data/hyprhub-themes"
backup_entry "${ICONS_DST}/HyprHub-Native" "data/icons/HyprHub-Native"
backup_entry "${ICONS_DST}/HyprHub-Apple" "data/icons/HyprHub-Apple"

# Local binaries that this installer manages
backup_entry "${BIN_DST}/clipboard-menu" "bin/clipboard-menu"
if [ -d "${QS_SRC}/bin" ]; then
    for bf in "${QS_SRC}/bin"/*; do
        [ -f "$bf" ] || continue
        name="$(basename "$bf")"
        backup_entry "${BIN_DST}/${name}" "bin/${name}"
    done
fi

if [ "$BACKUP_COUNT" -eq 0 ]; then
    info "Oldingi konfiguratsiya topilmadi (toza o'rnatish)."
    if [ "$DRY_RUN" = false ]; then
        rmdir "$BACKUP_DIR" 2>/dev/null || true
    fi
elif [ "$DRY_RUN" = false ]; then
    write_restore_script
    ok "${BACKUP_COUNT} ta obyekt saqlandi"
    kv "Joylashuv:" "$BACKUP_DIR"
    kv "Qaytarish:" "bash \"${BACKUP_DIR}/restore.sh\""
else
    info "${BACKUP_COUNT} ta obyekt backup qilinadi -> ${BACKUP_DIR}"
fi

if [ "$BACKUP_ONLY" = true ]; then
    printf '\n'
    term_rule
    printf '  %sBackup tayyor%s\n' "$C_BOLD$C_GOOD" "$C_RESET"
    term_rule
    printf '\n'
    exit 0
fi

# ---------------------------------------------------------------------------
# 2. Autonomous dependency installation (--noconfirm)
# ---------------------------------------------------------------------------
ensure_sudo() {
    if [ "${EUID:-$(id -u)}" -eq 0 ]; then
        return 0
    fi
    if ! command -v sudo >/dev/null 2>&1; then
        warn "sudo topilmadi. Paketlarni root sifatida o'rnating."
        return 1
    fi
    info "Paket o'rnatish uchun sudo ruxsati tekshirilmoqda..."
    if ! sudo -v; then
        warn "sudo ruxsati olinmadi. Paket o'rnatish o'tkazib yuborildi."
        return 1
    fi
    return 0
}

install_deps() {
    if [ "$SKIP_DEPS" = true ]; then
        info "--skip-deps: paket o'rnatish o'tkazib yuborildi"
        return 0
    fi
    if [ "$BACKUP_ONLY" = true ]; then
        info "--backup-only: paket o'rnatish o'tkazib yuborildi"
        return 0
    fi
    if ! command -v pacman >/dev/null 2>&1; then
        warn "pacman topilmadi (Arch bo'lmagan tizim). Paketlarni qo'lda o'rnating."
        return 0
    fi

    local repo_pkgs=(
        hypridle hyprlock rofi cliphist wl-clipboard grim slurp
        libpulse pipewire wireplumber networkmanager bluez bluez-utils
        python libnotify ttf-jetbrains-mono-nerd qt6-5compat qt6-svg
        qt6-wayland qt6ct jq curl rsync
        kitty thunar btop fastfetch wf-recorder
    )
    if [ "${HW_HAS_BL:-false}" = "true" ]; then
        repo_pkgs+=(brightnessctl)
    fi

    local missing_repo=()
    local pkg
    for pkg in "${repo_pkgs[@]}"; do
        if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
            missing_repo+=("$pkg")
        fi
    done

    local sudo_ready=false
    if [ "${#missing_repo[@]}" -gt 0 ]; then
        if [ "$DRY_RUN" = true ]; then
            info "[dry-run] sudo pacman -S --needed --noconfirm ${missing_repo[*]}"
        elif ensure_sudo; then
            sudo_ready=true
            info "O'rnatilmoqda (${#missing_repo[@]} ta paket): ${missing_repo[*]}"
            if run_quiet sudo pacman -S --needed --noconfirm "${missing_repo[@]}"; then
                ok "rasmiy Arch paketlari o'rnatildi"
            else
                warn "ba'zi rasmiy paketlarni o'rnatishda xatolik (log: $INSTALL_LOG)"
            fi
        fi
    else
        ok "barcha rasmiy Arch paketlari allaqachon o'rnatilgan"
    fi

    local aur_helper=""
    if command -v paru >/dev/null 2>&1; then
        aur_helper="paru"
    elif command -v yay >/dev/null 2>&1; then
        aur_helper="yay"
    fi

    local missing_aur=()
    if ! command -v qs >/dev/null 2>&1; then
        missing_aur+=(quickshell)
    fi
    if ! command -v hyprsunset >/dev/null 2>&1 && ! command -v wlsunset >/dev/null 2>&1; then
        missing_aur+=(hyprsunset)
    fi

    if [ "${#missing_aur[@]}" -gt 0 ]; then
        if [ -n "$aur_helper" ]; then
            if [ "$DRY_RUN" = true ]; then
                info "[dry-run] $aur_helper -S --needed --noconfirm ${missing_aur[*]}"
            elif [ "$sudo_ready" = true ] || ensure_sudo; then
                info "AUR orqali o'rnatilmoqda: ${missing_aur[*]}"
                if run_quiet "$aur_helper" -S --needed --noconfirm "${missing_aur[@]}"; then
                    ok "AUR paketlari o'rnatildi"
                else
                    warn "AUR xato: ${missing_aur[*]} (log: $INSTALL_LOG)"
                fi
            fi
        else
            warn "AUR yordamchisi (paru/yay) topilmadi. Qo'lda o'rnating: ${missing_aur[*]}"
        fi
    else
        ok "quickshell va yordamchi vositalar mavjud"
    fi
}

banner downloading
step 2 "Kerakli paketlar tekshirilmoqda va o'rnatilmoqda (--noconfirm)"
install_deps

if [ "$DRY_RUN" = true ]; then
    banner backup
    step 3 "Quickshell va ~/.local/bin skriptlari (dry-run)"
    info "O'rnatiladi -> ${QS_DST}"
    banner installing
    step 4 "Qurilma va GPU profili (dry-run)"
    info "scripts/hw_profile.py ishga tushiriladi"
    step 5 "HyprHub shriftlari (dry-run)"
    info "O'rnatiladi -> ${FONTS_DST}"
    step 6 "Dusk Slate / Matte Graphite temalari va ikonlar (dry-run)"
    info "Temalar -> ${THEMES_DST}"
    info "Ikonlar -> ${ICONS_DST}/HyprHub-{Native,Apple}"
    banner configuring
    step 7 "Hyprland, hypridle va hyprlock configlari (dry-run)"
    info "O'rnatiladi -> $(dirname "$HYPR_DST")"
    step 8 "Rofi temalari va clipboard-menu (dry-run)"
    info "O'rnatiladi -> ${ROFI_THEMES_DST}"
    banner verifying
    step 9 "Checksum tekshiruvi (dry-run)"
    step 10 "Hyprland reload va yakunlash (dry-run)"
    printf '\n'
    term_rule
    printf '  %sDry-run yakunlandi%s (hech qanday fayl o'\''zgartirilmadi)\n' "$C_BOLD$C_GOOD" "$C_RESET"
    term_rule
    printf '\n'
    exit 0
fi

# ---------------------------------------------------------------------------
# 2. Install Quickshell and ~/.local/bin scripts
# ---------------------------------------------------------------------------
step 3 "Quickshell va ~/.local/bin skriptlari o'rnatilmoqda"

mkdir -p "$XDG_CFG" "$(dirname "$HYPR_DST")" "$(dirname "$HYPR_HW_DST")" \
         "$HYPRHUB_CFG_DST" "$ROFI_THEMES_DST" "$BIN_DST" "$FONTS_DST" \
         "$THEMES_DST" "$ICONS_DST"

if [ -L "$QS_DST" ]; then
    rm -f "$QS_DST"
elif [ -d "$QS_DST" ]; then
    rm -rf "$QS_DST"
fi
cp -a "$QS_SRC" "$QS_DST"
find "$QS_DST" -type f -name '*.sh' -exec chmod +x {} +
ok "quickshell -> ${QS_DST}"

if [ -d "${QS_DST}/bin" ]; then
    find "${QS_DST}/bin" -type f -exec chmod +x {} +
    installed_bins=0
    for bf in "${QS_DST}/bin"/*; do
        [ -f "$bf" ] || continue
        name="$(basename "$bf")"
        if [ -L "${BIN_DST}/${name}" ]; then
            warn "Symlink o'tkazib yuborildi: ${BIN_DST}/${name}"
            continue
        fi
        install -m 0755 "$bf" "${BIN_DST}/${name}"
        installed_bins=$((installed_bins + 1))
    done
    ok "${installed_bins} ta skript -> ${BIN_DST}"
fi

# Stop legacy protect-eyes.sh loop (replaced by native EyeCare in v3.7.0)
if command -v pkill >/dev/null 2>&1; then
    pkill -f 'protect-eyes\.sh' >/dev/null 2>&1 || true
fi
rm -rf "${HOME}/.cache/protect-eyes"

# ---------------------------------------------------------------------------
# 3. Auto-detect hardware profile
# ---------------------------------------------------------------------------
step 4 "Qurilma va GPU profili aniqlanmoqda"

HW_FORM="laptop"
HW_GPU="generic"
HW_HAS_BAT="true"
HW_HAS_BL="true"
HW_REC=""

if command -v python3 >/dev/null 2>&1 && [ -f "${QS_DST}/scripts/hw_profile.py" ]; then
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
        kv "Qurilma turi:" "$HW_FORM"
        kv "GPU profili:" "$HW_GPU"
        kv "Batareya:" "$HW_HAS_BAT"
        kv "Backlight:" "$HW_HAS_BL"
        kv "Hardware config:" "$HYPR_HW_DST"
        if [ -n "$HW_REC" ]; then
            kv "Ixtiyoriy:" "${HW_REC//,/ }"
        fi
    else
        warn "hw_profile.py bo'sh javob qaytardi, standart profil saqlandi"
    fi
else
    warn "python3 yoki hw_profile.py topilmadi, standart profil saqlandi"
fi

# ---------------------------------------------------------------------------
# 4. Install HyprHub fonts
# ---------------------------------------------------------------------------
step 5 "HyprHub shriftlari o'rnatilmoqda"

if [ -d "${QS_DST}/assets/fonts" ]; then
    cp -f "${QS_DST}/assets/fonts/"HyprHub*.ttf "$FONTS_DST/" 2>/dev/null || true
    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f "$FONTS_DST" >/dev/null 2>&1 || true
    fi
    ok "shriftlar -> ${FONTS_DST}"
else
    info "assets/fonts topilmadi, o'tkazib yuborildi"
fi

# ---------------------------------------------------------------------------
# 5. Install HyprHub calm theme suite & custom SVG icon packs
# ---------------------------------------------------------------------------
step 6 "Temalar va ikon paketlari o'rnatilmoqda"

if [ -d "$THEMES_SRC" ]; then
    if [ -L "$THEMES_DST" ]; then
        warn "Symlink o'tkazib yuborildi: ${THEMES_DST}"
    else
        rm -rf "$THEMES_DST"
        cp -a "$THEMES_SRC" "$THEMES_DST"
        ok "Dusk Slate / Matte Graphite -> ${THEMES_DST}"
    fi

    for icon_pack in HyprHub-Native HyprHub-Apple; do
        icon_src="${THEMES_SRC}/icons/${icon_pack}"
        icon_dst="${ICONS_DST}/${icon_pack}"
        if [ -d "$icon_src" ]; then
            if [ -L "$icon_dst" ]; then
                warn "Symlink o'tkazib yuborildi: ${icon_dst}"
                continue
            fi
            rm -rf "$icon_dst"
            cp -a "$icon_src" "$icon_dst"
            ok "${icon_pack} ikonlari -> ${icon_dst}"
        fi
    done
else
    info "themes/ papkasi topilmadi, o'tkazib yuborildi"
fi

# ---------------------------------------------------------------------------
# 6. Install Hyprland, hypridle, and hyprlock configs
# ---------------------------------------------------------------------------
step 7 "Hyprland, hypridle va hyprlock configlari o'rnatilmoqda"

install -m 0644 "$HYPR_SRC" "$HYPR_DST"
ok "hyprland.lua -> ${HYPR_DST}"

if [ -f "${HYPRHUB_CFG_DST}/lock-config.json" ] && command -v python3 >/dev/null 2>&1 && [ -f "${QS_DST}/scripts/lock_config.py" ]; then
    python3 "${QS_DST}/scripts/lock_config.py" render --no-restart >/dev/null
    ok "mavjud lock-config.json asosida hypridle/hyprlock yangilandi"
elif [ "$HW_FORM" = "desktop" ] && command -v python3 >/dev/null 2>&1 && [ -f "${QS_DST}/scripts/lock_config.py" ]; then
    python3 "${QS_DST}/scripts/lock_config.py" apply-json '{"dimEnabled":false,"showBattery":false}' --no-restart >/dev/null
    ok "desktop profil: batareya va dim boshlang'ichda o'chirildi"
else
    install -m 0644 "$HYPRIDLE_SRC" "$HYPRIDLE_DST"
    install -m 0644 "$HYPRLOCK_SRC" "$HYPRLOCK_DST"
    ok "hypridle.conf va hyprlock.conf o'rnatildi"
fi

# ---------------------------------------------------------------------------
# 7. Install Rofi themes & clipboard-menu
# ---------------------------------------------------------------------------
step 8 "Rofi temalari va clipboard-menu o'rnatilmoqda"

install -m 0644 "${ROFI_THEMES_SRC}/grid.rasi" "${ROFI_THEMES_DST}/grid.rasi"
install -m 0644 "${ROFI_THEMES_SRC}/clipboard.rasi" "${ROFI_THEMES_DST}/clipboard.rasi"
install -m 0755 "$ROFI_BIN_SRC" "${BIN_DST}/clipboard-menu"
ok "grid.rasi, clipboard.rasi va clipboard-menu o'rnatildi"

# ---------------------------------------------------------------------------
# 8. Integrity verification & runtime tool check
# ---------------------------------------------------------------------------
step 9 "Butunlik va tizim vositalari tekshirilmoqda"

if command -v sha256sum >/dev/null 2>&1 && [ -f "${QS_DST}/CHECKSUMS.sha256" ]; then
    if (cd "$QS_DST" && sha256sum -c --quiet CHECKSUMS.sha256); then
        ok "CHECKSUMS.sha256: barcha fayllar tasdiqlandi"
    else
        warn "CHECKSUMS.sha256: ba'zi fayllar mos kelmadi (mahalliy o'zgarish bo'lishi mumkin)"
    fi
fi

MISSING_TOOLS=()
for tool in qs hyprctl hypridle hyprlock rofi cliphist wl-copy grim slurp pactl; do
    command -v "$tool" >/dev/null 2>&1 || MISSING_TOOLS+=("$tool")
done
if [ "$HW_HAS_BL" = "true" ] && ! command -v brightnessctl >/dev/null 2>&1; then
    MISSING_TOOLS+=("brightnessctl")
fi

if [ "${#MISSING_TOOLS[@]}" -eq 0 ]; then
    ok "barcha asosiy runtime vositalar mavjud"
else
    warn "topilmagan ixtiyoriy vositalar: ${MISSING_TOOLS[*]}"
fi

if ! command -v hyprsunset >/dev/null 2>&1 && ! command -v wlsunset >/dev/null 2>&1; then
    info "tungi o'qish uchun QML fallback ishlaydi (ixtiyoriy: hyprsunset)"
fi

# ---------------------------------------------------------------------------
# 9. Safe reload for live Hyprland session
# ---------------------------------------------------------------------------
step 10 "Jonli sessiya yangilanmoqda"

if command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    if hyprctl reload >/dev/null 2>&1; then
        ok "hyprctl reload bajarildi"
    else
        warn "hyprctl reload xato berdi, o'zingiz tekshiring"
    fi
    if command -v hypridle >/dev/null 2>&1; then
        pkill -xu "$(id -u)" hypridle >/dev/null 2>&1 || true
        nohup hypridle >/dev/null 2>&1 &
        ok "hypridle qayta ishga tushirildi"
    fi
else
    info "Hyprland sessiyasi aniqlanmadi (reload o'tkazib yuborildi)"
fi

# ---------------------------------------------------------------------------
# Final summary
# ---------------------------------------------------------------------------
banner done
printf '\n'
term_rule
printf '  %s%sO'\''rnatish yakunlandi%s  %sv%s (%s, GPU: %s)%s\n' \
    "$C_BOLD" "$C_GOOD" "$C_RESET" "$C_MUTED" "$VERSION" "$HW_FORM" "$HW_GPU" "$C_RESET"
term_rule

if [ "$BACKUP_COUNT" -gt 0 ]; then
    printf '\n  %sBackup (%d ta obyekt):%s\n' "$C_BOLD$C_FG" "$BACKUP_COUNT" "$C_RESET"
    printf '    %s%s%s\n' "$C_MUTED" "$BACKUP_DIR" "$C_RESET"
    printf '\n  %sTo'\''liq qaytarish (rollback):%s\n' "$C_BOLD$C_FG" "$C_RESET"
    printf '    %sbash "%s/restore.sh"%s\n' "$C_ACCENT" "$BACKUP_DIR" "$C_RESET"
fi

printf '\n  %sTemani qo'\''llash:%s\n' "$C_BOLD$C_FG" "$C_RESET"
printf '    %shyprhub-theme apply native%s  %s(Dusk Slate)%s\n' "$C_ACCENT" "$C_RESET" "$C_MUTED" "$C_RESET"
printf '    %shyprhub-theme apply apple%s   %s(Matte Graphite)%s\n' "$C_ACCENT" "$C_RESET" "$C_MUTED" "$C_RESET"

printf '\n  %sShellni qayta ishga tushirish:%s\n' "$C_BOLD$C_FG" "$C_RESET"
printf '    %shyprhub-shell restart%s\n' "$C_ACCENT" "$C_RESET"
if [ -f "$INSTALL_LOG" ]; then
    printf '  %sLog fayl:%s %s%s%s\n\n' "$C_MUTED" "$C_RESET" "$C_MUTED" "$INSTALL_LOG" "$C_RESET"
fi
