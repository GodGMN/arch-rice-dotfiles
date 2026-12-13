#!/usr/bin/env bash
# setup-grub.sh — safely install (or roll back) the custom Hyperion GRUB theme.
#
# Usage:
#   sudo ~/.config/theme-switcher/setup-grub.sh [ThemeName]   # install/update (default: active theme)
#   ~/.config/theme-switcher/setup-grub.sh --dry-run [Theme]  # build + preview without sudo or touching /boot
#   sudo ~/.config/theme-switcher/setup-grub.sh --rollback    # revert to stock GRUB menu
#
# Boot-safety invariants enforced before touching /boot/grub/grub.cfg:
#   1. Never alters GRUB_DEFAULT, GRUB_SAVEDEFAULT, GRUB_CMDLINE_LINUX*, or /etc/grub.d/*.
#   2. Never writes directly to /boot/grub/grub.cfg — generates /boot/grub/grub.cfg.new first.
#   3. Validates with grub-script-check and checks kernels, snapshots, savedefault=0, and theme wiring.
#   4. On ANY failure, restores /etc/default/grub automatically and leaves /boot/grub/grub.cfg untouched.
#   5. Theme files live directly in /boot/grub/themes/hyperion-grub/ (same btrfs @ subvolume as grub.cfg).

set -euo pipefail

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
GRUB_ETC="/etc/default/grub"
GRUB_CFG="/boot/grub/grub.cfg"
THEME_ID="hyperion-grub"
INSTALL_DIR="/boot/grub/themes/$THEME_ID"
THEME_TXT="$INSTALL_DIR/theme.txt"

MODE="install"
THEME_ARG=""

for arg in "$@"; do
    case "$arg" in
        --dry-run) MODE="dry-run" ;;
        --rollback|--uninstall) MODE="rollback" ;;
        -h|--help)
            sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        -*)
            echo "Unknown option: $arg" >&2
            exit 2
            ;;
        *)
            THEME_ARG="$arg"
            ;;
    esac
done

resolve_invoker() {
    INVOKER="${SUDO_USER:-$USER}"
    INVOKER_HOME=$(getent passwd "$INVOKER" | cut -d: -f6 || true)
    if [[ -z "$INVOKER_HOME" || ! -d "$INVOKER_HOME/.config/theme-switcher" ]]; then
        INVOKER=$(stat -c %U "$SCRIPT_DIR")
        INVOKER_HOME=$(getent passwd "$INVOKER" | cut -d: -f6)
    fi
}

as_invoker() {
    if [[ "$(id -u)" -eq 0 ]]; then
        runuser -u "$INVOKER" -- env HOME="$INVOKER_HOME" "$@"
    else
        "$@"
    fi
}

validate_theme_dir() {
    local dir="$1"
    local required=(
        "theme.txt" "background.png"
        "menu_nw.png" "menu_n.png" "menu_ne.png" "menu_w.png" "menu_c.png" "menu_e.png" "menu_sw.png" "menu_s.png" "menu_se.png"
        "select_nw.png" "select_n.png" "select_ne.png" "select_w.png" "select_c.png" "select_e.png" "select_sw.png" "select_s.png" "select_se.png"
        "terminal_box_nw.png" "terminal_box_n.png" "terminal_box_ne.png" "terminal_box_w.png" "terminal_box_c.png" "terminal_box_e.png" "terminal_box_sw.png" "terminal_box_s.png" "terminal_box_se.png"
        "progress_bar_nw.png" "progress_bar_n.png" "progress_bar_ne.png" "progress_bar_w.png" "progress_bar_c.png" "progress_bar_e.png" "progress_bar_sw.png" "progress_bar_s.png" "progress_bar_se.png"
        "progress_highlight_nw.png" "progress_highlight_n.png" "progress_highlight_ne.png" "progress_highlight_w.png" "progress_highlight_c.png" "progress_highlight_e.png" "progress_highlight_sw.png" "progress_highlight_s.png" "progress_highlight_se.png"
        "scrollbar_thumb_n.png" "scrollbar_thumb_c.png" "scrollbar_thumb_s.png"
        "hanken_18.pf2" "hanken_bold_18.pf2" "mono_14.pf2" "mono_med_16.pf2"
        "icons/arch.png" "icons/windows.png" "icons/snapshots.png" "icons/gnu-linux.png" "icons/os.png" "icons/submenu.png" "icons/recovery.png"
    )
    local missing=0
    for f in "${required[@]}"; do
        if [[ ! -s "$dir/$f" ]]; then
            echo "ERROR: missing or empty theme asset: $dir/$f" >&2
            missing=1
        fi
    done
    return "$missing"
}

validate_grub_cfg() {
    local cfg="$1"
    local expect_theme="$2"

    echo "==> Checking syntax with grub-script-check..."
    grub-script-check "$cfg"

    echo "==> Verifying boot entries and btrfs safety invariants..."
    if ! grep -q "vmlinuz-linux" "$cfg"; then
        echo "ERROR: no Linux kernel entry found in generated grub.cfg!" >&2
        return 1
    fi
    if [[ -f /boot/vmlinuz-linux-lts ]] && ! grep -q "vmlinuz-linux-lts" "$cfg"; then
        echo "ERROR: linux-lts is installed in /boot but missing from generated grub.cfg!" >&2
        return 1
    fi
    if grep -q "Windows" /etc/grub.d/40_custom 2>/dev/null && ! grep -q "Windows" "$cfg"; then
        echo "ERROR: Windows entry from 40_custom missing in generated grub.cfg!" >&2
        return 1
    fi
    if [[ -f /boot/grub/grub-btrfs.cfg ]] && ! grep -q "grub-btrfs.cfg" "$cfg"; then
        echo "ERROR: grub-btrfs snapshots submenu missing in generated grub.cfg!" >&2
        return 1
    fi
    if grep -Eq '^[[:space:]]*GRUB_SAVEDEFAULT[[:space:]]*=[[:space:]]*"?false"?' "$GRUB_ETC"; then
        local saved_count
        saved_count=$(grep -c '^[[:space:]]*savedefault' "$cfg" || true)
        if [[ "$saved_count" -ne 0 ]]; then
            echo "ERROR: generated grub.cfg contains $saved_count 'savedefault' line(s) while GRUB_SAVEDEFAULT=false!" >&2
            return 1
        fi
    fi
    if [[ "$expect_theme" == "yes" ]]; then
        if ! grep -q "insmod gfxmenu" "$cfg"; then
            echo "ERROR: insmod gfxmenu not emitted (is GRUB_TERMINAL_OUTPUT forced to console?)" >&2
            return 1
        fi
        if ! grep -q "$THEME_ID/theme.txt" "$cfg"; then
            echo "ERROR: theme path not found in generated grub.cfg!" >&2
            return 1
        fi
    fi
    echo "    All boot-safety checks passed."
}

resolve_invoker
BUILD_ROOT="$INVOKER_HOME/.config/theme-switcher/grub"

if [[ "$MODE" == "dry-run" ]]; then
    STAGING="$BUILD_ROOT/staging"
    PREVIEW="$BUILD_ROOT/preview.png"
    rm -rf "$STAGING"
    args=(build --out "$STAGING" --preview "$PREVIEW")
    [[ -n "$THEME_ARG" ]] && args=(build "$THEME_ARG" --out "$STAGING" --preview "$PREVIEW")
    as_invoker python3 "$SCRIPT_DIR/grub-lib.py" "${args[@]}"
    validate_theme_dir "$STAGING"
    echo "Dry run complete."
    echo "  Theme bundle: $STAGING"
    echo "  Preview PNG:  $PREVIEW"
    echo "  To install:   sudo $SCRIPT_DIR/setup-grub.sh ${THEME_ARG}"
    exit 0
fi

if [[ "$(id -u)" -ne 0 ]]; then
    echo "This operation updates /boot/grub and /etc/default/grub; re-running with sudo..."
    exec sudo "$0" "$@"
fi

TS=$(date +%Y%m%d-%H%M%S)
BACKUP_ETC="/etc/default/grub.bak-$TS"
BACKUP_CFG="/boot/grub/grub.cfg.bak-$TS"
PRE_HYPERION_ETC="/etc/default/grub.bak-pre-hyperion"

if [[ "$MODE" == "rollback" ]]; then
    echo "==> Rolling back Hyperion GRUB theme..."
    cp -a "$GRUB_ETC" "$BACKUP_ETC"
    cp -a "$GRUB_CFG" "$BACKUP_CFG"

    if grep -Eq '^[[:space:]]*GRUB_THEME=' "$GRUB_ETC"; then
        sed -i 's|^[[:space:]]*GRUB_THEME=.*|#GRUB_THEME="/path/to/gfxtheme"|' "$GRUB_ETC"
    fi

    CFG_NEW="/boot/grub/grub.cfg.new"
    rm -f "$CFG_NEW"
    if ! env LANG=C grub-mkconfig -o "$CFG_NEW" || ! validate_grub_cfg "$CFG_NEW" "no"; then
        echo "Rollback validation failed; restoring $GRUB_ETC" >&2
        cp -a "$BACKUP_ETC" "$GRUB_ETC"
        rm -f "$CFG_NEW"
        exit 1
    fi
    chmod 600 "$CFG_NEW"
    mv -f "$CFG_NEW" "$GRUB_CFG"
    echo "Done. Stock GRUB menu restored. (Theme files in $INSTALL_DIR left untouched; safe to remove.)"
    exit 0
fi

# ---- Install / update ----
if grep -Eq '^[[:space:]]*GRUB_TERMINAL_OUTPUT[[:space:]]*=[[:space:]]*"?console"?' "$GRUB_ETC"; then
    echo "ERROR: GRUB_TERMINAL_OUTPUT=console is active in $GRUB_ETC; gfxmenu requires gfxterm." >&2
    exit 1
fi

STAGING="$BUILD_ROOT/staging"
PREVIEW="$BUILD_ROOT/preview.png"
rm -rf "$STAGING"
build_args=(build --out "$STAGING" --preview "$PREVIEW")
[[ -n "$THEME_ARG" ]] && build_args=(build "$THEME_ARG" --out "$STAGING" --preview "$PREVIEW")
echo "==> Building Hyperion GRUB theme assets..."
as_invoker python3 "$SCRIPT_DIR/grub-lib.py" "${build_args[@]}"
validate_theme_dir "$STAGING"

echo "==> Backing up $GRUB_ETC and $GRUB_CFG..."
[[ -f "$PRE_HYPERION_ETC" ]] || cp -a "$GRUB_ETC" "$PRE_HYPERION_ETC"
cp -a "$GRUB_ETC" "$BACKUP_ETC"
cp -a "$GRUB_CFG" "$BACKUP_CFG"

echo "==> Installing theme into $INSTALL_DIR..."
mkdir -p /boot/grub/themes
rm -rf "${INSTALL_DIR}.new"
cp -r "$STAGING" "${INSTALL_DIR}.new"
chown -R root:root "${INSTALL_DIR}.new"
find "${INSTALL_DIR}.new" -type d -exec chmod 755 {} +
find "${INSTALL_DIR}.new" -type f -exec chmod 644 {} +
rm -rf "$INSTALL_DIR"
mv "${INSTALL_DIR}.new" "$INSTALL_DIR"

echo "==> Setting GRUB_THEME=$THEME_TXT in $GRUB_ETC..."
if grep -Eq '^[[:space:]]*#?[[:space:]]*GRUB_THEME=' "$GRUB_ETC"; then
    sed -i "s|^[[:space:]]*#\\?[[:space:]]*GRUB_THEME=.*|GRUB_THEME=\"$THEME_TXT\"|" "$GRUB_ETC"
else
    printf '\nGRUB_THEME="%s"\n' "$THEME_TXT" >> "$GRUB_ETC"
fi

CFG_NEW="/boot/grub/grub.cfg.new"
rm -f "$CFG_NEW"
echo "==> Generating $CFG_NEW..."
if ! env LANG=C grub-mkconfig -o "$CFG_NEW" || ! validate_grub_cfg "$CFG_NEW" "yes"; then
    echo "ERROR: Validation failed! Restoring $GRUB_ETC and leaving $GRUB_CFG untouched." >&2
    cp -a "$BACKUP_ETC" "$GRUB_ETC"
    rm -f "$CFG_NEW"
    exit 1
fi

chmod 600 "$CFG_NEW"
mv -f "$CFG_NEW" "$GRUB_CFG"

echo ""
echo "Done! Hyperion GRUB theme is installed and verified."
echo "  - Preview:   $PREVIEW"
echo "  - Backups:   $BACKUP_ETC , $BACKUP_CFG"
echo "  - Roll back: sudo $SCRIPT_DIR/setup-grub.sh --rollback"
