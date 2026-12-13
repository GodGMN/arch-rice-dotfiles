#!/usr/bin/env bash
# Run as a regular user. All destinations are disposable, including the backup.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp/alex XDG_CACHE_HOME=$tmp/cache
mkdir -m700 "$HOME" "$HOME/.config" "$HOME/.config/hypr"
printf 'my old config\n' > "$HOME/.config/hypr/hyprland.lua"
printf 'return {layout = "de"}\n' > "$HOME/.config/hypr/local.lua"
ln -s personal-config "$HOME/.config/hypr/launch-origin.lua"
echo "Private settings" > "$HOME/.config/hypr/personal-config"
mkdir -p "$HOME/.local/bin"
install -m 600 home/.local/bin/cliphist-store-text "$HOME/.local/bin/cliphist-store-text"

./install.sh > "$tmp/preview"
grep -q '.config/hypr/hyprland.lua' "$tmp/preview"
grep -qx 'my old config' "$HOME/.config/hypr/hyprland.lua"
grep -q 'Executable flag: .local/bin/cliphist-store-text' "$tmp/preview"
[[ ! -e $HOME/.dotfiles-backup && ! -x $HOME/.local/bin/cliphist-store-text ]]
! ./install.sh --typo 2>/dev/null || exit 1
echo 'PASS preview and argument validation'

./install.sh --yes --skip-build > "$tmp/install"
backups=("$HOME"/.dotfiles-backup/*)
bk=${backups[0]}
[[ -s $bk/.files && $(stat -c %a "$bk") == 700 ]]
grep -qx 'my old config' "$bk/.config/hypr/hyprland.lua"
[[ $(readlink "$bk/.config/hypr/launch-origin.lua") == personal-config ]]
for d in "$HOME" "$HOME/.config" "$HOME/.config/hypr"; do [[ $(stat -c %a "$d") == 700 ]]; done
grep -qx 'return {layout = "de"}' "$HOME/.config/hypr/local.lua"
grep -Fq "$HOME/.local/bin/launch-here" "$HOME/.config/hypr/hyprland.lua"
grep -Fq ' + period' "$HOME/.config/hypr/hyprland.lua"
if grep -Eq 'theseus|<serial>|xwayland-primary|discord|syncthing|fcitx5' "$HOME/.config/hypr/hyprland.lua"; then exit 1; fi
[[ -x $HOME/.local/bin/wallpaper-restore && -f $HOME/.config/quickshell/EmojiPicker.qml ]]
[[ -x $HOME/.local/bin/cliphist-store-text ]]
grep -qx 'QtVersion=6' "$HOME/.config/theme-switcher/sddm-configs/metadata.desktop"
[[ -f $HOME/.config/hypr/themes.d/current-theme.lua && -f $HOME/.config/kitty/current-theme.conf ]]
[[ -f $HOME/.config/theme-switcher/current-theme && -x $HOME/.config/theme-switcher/setup-grub.sh && -x $HOME/.config/theme-switcher/setup-plymouth.sh ]]
[[ -z $(find "$HOME/.config" -xtype l -print -quit) ]]
echo 'PASS private modes, local settings, original backups, portable paths and theme links'

./install.sh --yes --skip-build > "$tmp/repeat"
grep -q 'Already up to date' "$tmp/repeat"
[[ $(find "$HOME/.dotfiles-backup" -name .files | wc -l) == 1 ]]
echo 'PASS repeat install'

echo 'later edit' >> "$HOME/.config/hypr/hyprland.lua"
./restore.py "$bk" > "$tmp/plan"
grep -q 'later edit' "$HOME/.config/hypr/hyprland.lua"
./restore.py "$bk" --yes > "$tmp/undo"
grep -qx 'my old config' "$HOME/.config/hypr/hyprland.lua"
grep -qx 'later edit' "$HOME"/.dotfiles-backup/saved-*/.config/hypr/hyprland.lua
[[ $(readlink "$HOME/.config/hypr/launch-origin.lua") == personal-config ]]
[[ ! -e $HOME/.config/quickshell/EmojiPicker.qml && -f $HOME/.config/hypr/local.lua ]]
grep -qx 'Private settings' "$HOME/.config/hypr/personal-config"
[[ $(stat -c %a "$HOME/.local/bin/cliphist-store-text") == 600 ]]
echo 'PASS rollback restores originals, saves edits and leaves personal files alone'

export HOME=$tmp/linked
mkdir -p "$HOME" "$tmp/managed"
ln -s "$tmp/managed" "$HOME/.config"
if ./install.sh --yes --skip-build >"$tmp/out" 2>&1; then exit 1; fi
[[ -L $HOME/.config && ! -e $HOME/.local && ! -e $HOME/.dotfiles-backup ]]
echo 'PASS linked config directory rejected before copying'
