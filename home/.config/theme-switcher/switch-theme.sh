#!/bin/sh

set -e

# Greeter-readable artifacts (sddm/live/) live under ~/.config, so they must
# not inherit a private umask.
umask 022

THEME_NAME="$1"
THEME_DIR="$HOME/.config/theme-switcher/themes/$THEME_NAME"
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

# Validate input
if [ -z "$THEME_NAME" ]; then
    echo "Usage: $0 <theme-name>"
    exit 1
fi

if [ ! -d "$THEME_DIR" ]; then
    echo "Error: Theme '$THEME_NAME' not found at $THEME_DIR"
    exit 1
fi

echo "Switching to theme: $THEME_NAME"
mkdir -p "$HOME/.config/hypr/themes.d" "$HOME/.config/kitty" "$HOME/.config/tmux"

# Helper function to safely symlink files
safe_link() {
    local src="$1"
    local dst="$2"

    if [ -f "$src" ]; then
        ln -sf "$src" "$dst"
        echo "  ✓ Linked $(basename "$src")"
        return 0
    else
        echo "  ✗ $(basename "$src") not found, skipping"
        return 1
    fi
}

# Wallpaper
echo "Setting wallpaper..."
WALLPAPER=""
for ext in jpg jpeg png; do
    if [ -f "$THEME_DIR/wallpaper.$ext" ]; then
        WALLPAPER="$THEME_DIR/wallpaper.$ext"
        break
    fi
done

if [ -n "$WALLPAPER" ]; then
    if command -v awww >/dev/null 2>&1; then
        # Guarded so a transient awww failure can't abort the whole switch
        if awww img "$WALLPAPER" \
            --transition-type wipe \
            --transition-angle 30 \
            --transition-duration 0.8 \
            --transition-fps 60; then
            echo "  ✓ Wallpaper set"
        else
            echo "  ✗ awww failed, continuing"
        fi
    else
        echo "  ✗ awww not installed, skipping wallpaper"
    fi
else
    echo "  ✗ No wallpaper found"
fi

# Record active theme name so Quickshell (and lock screen) can load the exact
# palette synchronously before frame 0 without flashing a fallback theme.
printf '%s\n' "$THEME_NAME" > "$SCRIPT_DIR/current-theme"

# Kitty
echo "Configuring kitty..."
if safe_link "$THEME_DIR/kitty.conf" "$HOME/.config/kitty/current-theme.conf"; then
    if command -v pkill >/dev/null 2>&1; then
        pkill -x -SIGUSR1 kitty 2>/dev/null || true
    fi
fi

# Hyprland
echo "Configuring hyprland..."
if safe_link "$THEME_DIR/hyprland.lua" "$HOME/.config/hypr/themes.d/current-theme.lua"; then
    if command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 && echo "  ✓ Hyprland reloaded" || echo "  · Hyprland not running, it will pick the theme up at login"
    fi
fi

# tmux — per-theme file is a pure @c-* palette; layout lives once in
# ~/.config/tmux/theme.conf and references those variables, so both must be
# re-sourced (palette first) to apply a switch live.
echo "Configuring tmux..."
mkdir -p "$HOME/.config/tmux"
if safe_link "$THEME_DIR/tmux.conf" "$HOME/.config/tmux/current-theme.conf"; then
    # NB: no `pgrep -x tmux` here — tmux >= 3.5 names its processes
    # "tmux: server"/"tmux: client", so an exact match never hits and the
    # live reload would be silently skipped.
    if command -v tmux >/dev/null 2>&1 && pgrep tmux >/dev/null 2>&1; then
        for sock in "" /tmp/tmux-$(id -u)/*/default; do
            [ -n "$sock" ] && { [ -S "$sock" ] || continue; }
            if [ -n "$sock" ]; then t="tmux -S $sock"; else t="tmux"; fi
            $t source-file "$HOME/.config/tmux/current-theme.conf" 2>/dev/null || true
            $t source-file "$HOME/.config/tmux/theme.conf" 2>/dev/null || true
        done
        echo "  ✓ tmux reloaded"
    fi
fi

# GTK apps (Thunar, Firefox, anything not Qt). GTK has no accent-colour
# concept we can drive per theme, so follow the theme's light/dark instead:
# that is the difference that actually reads wrong when it is missing.
echo "Configuring GTK..."
GTK_VARIANT="dark"
GTK_ICONS="Papirus-Dark"
# YoRHa is light-by-design (sepia paper) but its name says nothing about it.
case "$THEME_NAME" in
    *Light*|*light*|YoRHa) GTK_VARIANT="light"; GTK_ICONS="Papirus-Light" ;;
esac
if [ "$GTK_VARIANT" = "light" ]; then
    GTK_THEME_NAME="adw-gtk3"
    GTK_PREFER_DARK=0
else
    GTK_THEME_NAME="adw-gtk3-dark"
    GTK_PREFER_DARK=1
fi

for gtkdir in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"; do
    [ -f "$gtkdir/settings.ini" ] || continue
    sed -i         -e "s/^gtk-theme-name=.*/gtk-theme-name=$GTK_THEME_NAME/"         -e "s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$GTK_ICONS/"         -e "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$GTK_PREFER_DARK/"         "$gtkdir/settings.ini"
done

# GSettings for apps that read it rather than settings.ini.
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME_NAME" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface icon-theme "$GTK_ICONS" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface color-scheme         "$([ "$GTK_VARIANT" = "light" ] && echo prefer-light || echo prefer-dark)" 2>/dev/null || true
fi
echo "  ✓ GTK set to $GTK_THEME_NAME with $GTK_ICONS"

# Brave (Omarchy-style live theming via managed policy): brave-theme-sync is
# the single owner of the color policy. It blends the theme accent
# (hyprland.lua) into the theme background (kitty.conf) for a muted frame
# tint, retints the new-tab background, and pushes policies to the running
# browser with --refresh-platform-policy. Called here once all theme links
# and the GTK color-scheme are in place; nothing else writes it, so colours
# never conflict.
echo "Configuring brave..."
BTS=$(command -v brave-theme-sync 2>/dev/null || true)
[ -z "$BTS" ] && [ -x "$HOME/.local/bin/brave-theme-sync" ] && BTS="$HOME/.local/bin/brave-theme-sync"
if [ -n "$BTS" ]; then
    if "$BTS" >/dev/null 2>&1; then
        echo "  ✓ Brave themed (muted tint from theme accent + background)"
    else
        echo "  · Brave/Helium not themed (optional: needs a writable /etc/brave/policies/managed)"
    fi
else
    echo "  ✗ brave-theme-sync not found, skipping"
fi


# Quickshell shell (bar, launcher, popovers, OSD, lock)
echo "Configuring quickshell..."
if command -v qs >/dev/null 2>&1; then
    qs ipc call theme reload 2>/dev/null && echo "  ✓ Shell re-tinted" || echo "  ✗ Shell not running, skipping"
fi

# fcitx5 candidate window (the Japanese conversion popup). Drawn by fcitx5's
# own classicui, not by the shell, so it needs its own generated skin --
# derived from the same kitty.conf/palette.conf this script just linked.
echo "Configuring fcitx5..."
FTS=$(command -v fcitx5-theme-sync 2>/dev/null || true)
[ -z "$FTS" ] && [ -x "$HOME/.local/bin/fcitx5-theme-sync" ] && FTS="$HOME/.local/bin/fcitx5-theme-sync"
if [ -n "$FTS" ] && command -v fcitx5 >/dev/null 2>&1; then
    "$FTS" || echo "  ✗ fcitx5-theme-sync failed, continuing"
else
    echo "  · fcitx5 not installed, skipping"
fi

# Discord (Vencord QuickCSS): surfaces, accent and a Nitro-style gradient
# from the theme colours; Vencord repaints live when the file changes.
echo "Configuring discord..."
DTS=$(command -v discord-theme-sync 2>/dev/null || true)
[ -z "$DTS" ] && [ -x "$HOME/.local/bin/discord-theme-sync" ] && DTS="$HOME/.local/bin/discord-theme-sync"
if [ -n "$DTS" ] && [ -d "$HOME/.config/Vencord" ]; then
    "$DTS" || echo "  ✗ discord-theme-sync failed, continuing"
else
    echo "  · Discord/Vencord not set up, skipping"
fi

# SDDM greeter (login screen). Derived from the same sources the shell reads
# (Theme.qml re-tints from kitty.conf; the wallpaper is the theme's own), so
# the greeter matches by construction instead of via hand-edited copies.
# Published to sddm/live/, which the installed greeter theme follows through a
# symlink created once by setup-sddm.sh — switching needs no root.
echo "Configuring SDDM greeter..."
. "$SCRIPT_DIR/sddm-lib.sh"
if sddm_apply_live "$THEME_NAME"; then
    # Keep the per-theme copy in step for preview-sddm.sh.
    mkdir -p "$THEME_DIR/sddm"
    SDDM_WALL=$(sddm_wallpaper "$THEME_NAME") || SDDM_WALL=""
    if sddm_conf "$THEME_NAME" "$SDDM_WALL" > "$THEME_DIR/sddm/theme.conf"; then
        chmod 644 "$THEME_DIR/sddm/theme.conf"
    fi
    if sddm_status >/dev/null 2>&1; then
        echo "  ✓ Login screen now follows '$THEME_NAME' (picked up at next logout/reboot)"
    else
        echo "  ✗ Greeter not wired to the live config yet — run once:"
        echo "      sudo ~/.config/theme-switcher/setup-sddm.sh"
    fi
else
    echo "  ✗ Could not derive SDDM colours, skipping"
fi

echo ""
echo "Theme '$THEME_NAME' applied successfully!"
