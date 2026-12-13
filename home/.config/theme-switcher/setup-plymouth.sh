#!/usr/bin/env bash
# setup-plymouth.sh — safely install (or roll back) the Hyperion Ring Plymouth splash.
#
# Usage:
#   sudo ~/.config/theme-switcher/setup-plymouth.sh [ThemeName]   # install/update (default: active theme)
#   ~/.config/theme-switcher/setup-plymouth.sh --dry-run [Theme]  # build + preview without sudo
#   sudo ~/.config/theme-switcher/setup-plymouth.sh --rollback    # revert mkinitcpio + GRUB to text boot
#
# Boot-safety invariants:
#   1. Backs up /etc/mkinitcpio.conf, /etc/default/grub, /boot/grub/grub.cfg, and /boot/initramfs-linux*.img.
#   2. Never alters GRUB_DEFAULT, GRUB_SAVEDEFAULT, or existing kernel args (e.g. nvidia_drm.modeset=1).
#   3. Rebuilds initramfs via mkinitcpio -P first; on failure restores mkinitcpio.conf + initramfs and aborts.
#   4. Validates grub.cfg.new with grub-script-check + kernel/Windows/snapshots/savedefault checks before swap.

set -euo pipefail

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MKINITCPIO_CONF="/etc/mkinitcpio.conf"
GRUB_ETC="/etc/default/grub"
GRUB_CFG="/boot/grub/grub.cfg"
THEME_ID="hyperion-plymouth"
INSTALL_DIR="/usr/share/plymouth/themes/$THEME_ID"

SPLASH_ARGS=(quiet splash rd.systemd.show_status=auto udev.log_priority=3 vt.global_cursor_default=0)
NVIDIA_MODS=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)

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
        "${THEME_ID}.plymouth" "${THEME_ID}.script"
        "background.png" "ring-track.png" "logo.png"
        "label-boot.png" "label-shutdown.png" "label-reboot.png"
        "lock-box.png" "dot.png"
        "ring-00.png" "ring-29.png" "ring-59.png"
    )
    local missing=0
    for f in "${required[@]}"; do
        if [[ ! -s "$dir/$f" ]]; then
            echo "ERROR: missing or empty Plymouth asset: $dir/$f" >&2
            missing=1
        fi
    done
    return "$missing"
}

validate_grub_cfg() {
    local cfg="$1"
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
    echo "    All boot-safety checks passed."
}

edit_mkinitcpio() {
    local action="$1"  # add | remove
    local use_nvidia="$2"  # yes | no
    python3 - "$MKINITCPIO_CONF" "$action" "$use_nvidia" << 'PY'
import re, sys
from pathlib import Path

conf_path = Path(sys.argv[1])
action = sys.argv[2]
use_nvidia = sys.argv[3] == "yes"
text = conf_path.read_text(encoding="utf-8")

nvidia_mods = ["nvidia", "nvidia_modeset", "nvidia_uvm", "nvidia_drm"]

def patch_array(src: str, var: str, transform):
    pat = re.compile(rf'^({var}=\()([^)]*)(\))', re.M)
    m = pat.search(src)
    if not m:
        raise RuntimeError(f"Could not find {var}=(...) in {conf_path}")
    items = m.group(2).split()
    new_items = transform(items)
    repl = f"{m.group(1)}{' '.join(new_items)}{m.group(3)}"
    return src[:m.start()] + repl + src[m.end():]

if action == "add":
    if use_nvidia:
        def add_mods(items):
            out = list(items)
            for mod in nvidia_mods:
                if mod not in out:
                    out.append(mod)
            return out
        text = patch_array(text, "MODULES", add_mods)

    def add_hook(items):
        if "plymouth" in items:
            return items
        out = list(items)
        for anchor in ("sd-vconsole", "systemd", "udev"):
            if anchor in out:
                idx = out.index(anchor) + 1
                out.insert(idx, "plymouth")
                return out
        out.append("plymouth")
        return out
    text = patch_array(text, "HOOKS", add_hook)
else:
    text = patch_array(text, "HOOKS", lambda items: [x for x in items if x != "plymouth"])
    if use_nvidia:
        text = patch_array(text, "MODULES", lambda items: [x for x in items if x not in nvidia_mods])

conf_path.write_text(text, encoding="utf-8")
PY
}

edit_grub_cmdline() {
    local action="$1"  # add | remove
    python3 - "$GRUB_ETC" "$action" "${SPLASH_ARGS[@]}" << 'PY'
import re, sys
from pathlib import Path

grub_path = Path(sys.argv[1])
action = sys.argv[2]
splash_args = sys.argv[3:]
text = grub_path.read_text(encoding="utf-8")

pat = re.compile(r'^(GRUB_CMDLINE_LINUX_DEFAULT=)"([^"]*)"', re.M)
m = pat.search(text)
if not m:
    raise RuntimeError(f"Could not find GRUB_CMDLINE_LINUX_DEFAULT in {grub_path}")

tokens = m.group(2).split()
if action == "add":
    # Prepend splash/quiet args while keeping existing args (e.g. loglevel=3, nvidia_drm.modeset=1) intact
    new_tokens = list(tokens)
    for arg in reversed(splash_args):
        if arg not in new_tokens:
            new_tokens.insert(0, arg)
else:
    remove_set = set(splash_args)
    new_tokens = [t for t in tokens if t not in remove_set]

repl = f'{m.group(1)}"{" ".join(new_tokens)}"'
text = text[:m.start()] + repl + text[m.end():]
grub_path.write_text(text, encoding="utf-8")
PY
}

resolve_invoker
BUILD_ROOT="$INVOKER_HOME/.config/theme-switcher/plymouth"

if [[ "$MODE" == "dry-run" ]]; then
    STAGING="$BUILD_ROOT/staging"
    PREVIEW="$BUILD_ROOT/preview.png"
    rm -rf "$STAGING"
    args=(build --out "$STAGING" --preview "$PREVIEW")
    [[ -n "$THEME_ARG" ]] && args=(build "$THEME_ARG" --out "$STAGING" --preview "$PREVIEW")
    as_invoker python3 "$SCRIPT_DIR/plymouth-lib.py" "${args[@]}"
    validate_theme_dir "$STAGING"
    echo "Dry run complete."
    echo "  Theme bundle: $STAGING"
    echo "  Preview PNG:  $PREVIEW"
    echo "  To install:   sudo $SCRIPT_DIR/setup-plymouth.sh ${THEME_ARG}"
    exit 0
fi

if [[ "$(id -u)" -ne 0 ]]; then
    echo "This operation updates Plymouth, mkinitcpio, and GRUB; re-running with sudo..."
    exec sudo "$0" "$@"
fi

TS=$(date +%Y%m%d-%H%M%S)
BACKUP_MK="/etc/mkinitcpio.conf.bak-$TS"
PRE_MK="/etc/mkinitcpio.conf.bak-pre-hyperion-plymouth"
BACKUP_ETC="/etc/default/grub.bak-$TS"
PRE_ETC="/etc/default/grub.bak-pre-hyperion-plymouth"
BACKUP_CFG="/boot/grub/grub.cfg.bak-$TS"
IMG_BACKUP_DIR="/var/tmp/hyperion-plymouth-initramfs-bak-$TS"

HAS_NVIDIA="no"
if modinfo nvidia >/dev/null 2>&1 || pacman -Qq nvidia-open nvidia-open-lts nvidia nvidia-lts >/dev/null 2>&1; then
    HAS_NVIDIA="yes"
fi

if [[ "$MODE" == "rollback" ]]; then
    echo "==> Rolling back Hyperion Plymouth splash..."
    cp -a "$MKINITCPIO_CONF" "$BACKUP_MK"
    cp -a "$GRUB_ETC" "$BACKUP_ETC"
    cp -a "$GRUB_CFG" "$BACKUP_CFG"

    if [[ -f "$PRE_MK" ]]; then
        cp -a "$PRE_MK" "$MKINITCPIO_CONF"
    else
        edit_mkinitcpio remove "$HAS_NVIDIA"
    fi
    edit_grub_cmdline remove

    echo "==> Rebuilding initramfs..."
    if ! mkinitcpio -P; then
        echo "ERROR: mkinitcpio -P failed during rollback; restoring $MKINITCPIO_CONF" >&2
        cp -a "$BACKUP_MK" "$MKINITCPIO_CONF"
        exit 1
    fi

    CFG_NEW="/boot/grub/grub.cfg.new"
    rm -f "$CFG_NEW"
    if ! env LANG=C grub-mkconfig -o "$CFG_NEW" || ! validate_grub_cfg "$CFG_NEW"; then
        echo "ERROR: GRUB validation failed during rollback; restoring $GRUB_ETC" >&2
        cp -a "$BACKUP_ETC" "$GRUB_ETC"
        rm -f "$CFG_NEW"
        exit 1
    fi
    chmod 600 "$CFG_NEW"
    mv -f "$CFG_NEW" "$GRUB_CFG"
    echo "Done. Reverted to standard text boot (plymouth package itself left installed)."
    exit 0
fi

# ---- Install / update ----
if ! command -v plymouth-set-default-theme >/dev/null 2>&1; then
    echo "==> Installing plymouth package..."
    pacman -S --needed --noconfirm plymouth
fi

STAGING="$BUILD_ROOT/staging"
PREVIEW="$BUILD_ROOT/preview.png"
rm -rf "$STAGING"
build_args=(build --out "$STAGING" --preview "$PREVIEW")
[[ -n "$THEME_ARG" ]] && build_args=(build "$THEME_ARG" --out "$STAGING" --preview "$PREVIEW")
echo "==> Building Hyperion Ring Plymouth theme..."
as_invoker python3 "$SCRIPT_DIR/plymouth-lib.py" "${build_args[@]}"
validate_theme_dir "$STAGING"

echo "==> Backing up mkinitcpio.conf, /etc/default/grub, grub.cfg, and existing initramfs..."
[[ -f "$PRE_MK" ]] || cp -a "$MKINITCPIO_CONF" "$PRE_MK"
[[ -f "$PRE_ETC" ]] || cp -a "$GRUB_ETC" "$PRE_ETC"
cp -a "$MKINITCPIO_CONF" "$BACKUP_MK"
cp -a "$GRUB_ETC" "$BACKUP_ETC"
cp -a "$GRUB_CFG" "$BACKUP_CFG"
mkdir -p "$IMG_BACKUP_DIR"
cp -a /boot/initramfs-linux*.img "$IMG_BACKUP_DIR/"

echo "==> Installing theme into $INSTALL_DIR..."
mkdir -p /usr/share/plymouth/themes
rm -rf "${INSTALL_DIR}.new"
cp -r "$STAGING" "${INSTALL_DIR}.new"
chown -R root:root "${INSTALL_DIR}.new"
find "${INSTALL_DIR}.new" -type d -exec chmod 755 {} +
find "${INSTALL_DIR}.new" -type f -exec chmod 644 {} +
rm -rf "$INSTALL_DIR"
mv "${INSTALL_DIR}.new" "$INSTALL_DIR"

echo "==> Configuring $MKINITCPIO_CONF (NVIDIA early KMS: $HAS_NVIDIA, plymouth hook)..."
edit_mkinitcpio add "$HAS_NVIDIA"

echo "==> Selecting default Plymouth theme ($THEME_ID)..."
plymouth-set-default-theme "$THEME_ID"

echo "==> Rebuilding initramfs with mkinitcpio -P..."
if ! mkinitcpio -P; then
    echo "ERROR: mkinitcpio -P failed! Restoring $MKINITCPIO_CONF and previous initramfs images..." >&2
    cp -a "$BACKUP_MK" "$MKINITCPIO_CONF"
    cp -a "$IMG_BACKUP_DIR"/initramfs-linux*.img /boot/
    rm -rf "$IMG_BACKUP_DIR"
    exit 1
fi
rm -rf "$IMG_BACKUP_DIR"

for img in /boot/initramfs-linux-lts.img /boot/initramfs-linux.img; do
    [[ -f "$img" ]] || continue
    if ! lsinitcpio "$img" | grep -q "usr/share/plymouth/themes/$THEME_ID/${THEME_ID}.plymouth"; then
        echo "ERROR: $THEME_ID not found inside $img!" >&2
        exit 1
    fi
done
echo "    Verified $THEME_ID embedded in initramfs images."

echo "==> Enabling quiet splash flags in $GRUB_ETC..."
edit_grub_cmdline add

CFG_NEW="/boot/grub/grub.cfg.new"
rm -f "$CFG_NEW"
echo "==> Generating and validating $CFG_NEW..."
if ! env LANG=C grub-mkconfig -o "$CFG_NEW" || ! validate_grub_cfg "$CFG_NEW"; then
    echo "ERROR: GRUB validation failed! Restoring $GRUB_ETC and leaving $GRUB_CFG untouched." >&2
    cp -a "$BACKUP_ETC" "$GRUB_ETC"
    rm -f "$CFG_NEW"
    exit 1
fi

chmod 600 "$CFG_NEW"
mv -f "$CFG_NEW" "$GRUB_CFG"

echo ""
echo "Done! Hyperion Ring Plymouth splash is installed and verified."
echo "  - Theme:     $THEME_ID ($(plymouth-set-default-theme))"
echo "  - Preview:   $PREVIEW"
echo "  - Backups:   $PRE_MK , $PRE_ETC , $BACKUP_CFG"
echo "  - Roll back: sudo $SCRIPT_DIR/setup-plymouth.sh --rollback"
