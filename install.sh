#!/usr/bin/env bash
# install.sh: copy this desktop into your $HOME.
#   ./install.sh          dry run: lists what it would write, touches nothing
#   ./install.sh --yes    install. Every file it replaces is kept in
#                         ~/.dotfiles-backup/<date>/ (same relative path).
# It never deletes your files. It does not install packages, change your
# monitors or apply a theme: see README.md / AGENTS.md for those steps.
set -euo pipefail
cd "$(dirname "$0")"
command -v rsync >/dev/null || { echo "install.sh: needs rsync (sudo pacman -S rsync)" >&2; exit 1; }

BK="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
if [ "${1:-}" != "--yes" ]; then
  echo "Dry run. Would write into $HOME (replaced files backed up to $BK):"
  rsync -a --dry-run --itemize-changes home/ "$HOME/" | { grep -v '^\.d' || echo "(nothing: already installed)"; } | sed 's/^/  /'
  echo; echo "Run ./install.sh --yes to do it."
  exit 0
fi

rsync -a --backup --backup-dir="$BK" home/ "$HOME/"

# Absolute paths: the configs were written for /home/sergio.
if [ "$HOME" != /home/sergio ]; then
  ( cd home && find . -type f -print0 ) | while IFS= read -r -d '' f; do
    t="$HOME/${f#./}"
    if grep -Iq . "$t" 2>/dev/null && grep -q /home/sergio "$t"; then
      sed -i "s#/home/sergio#$(printf '%s' "$HOME" | sed 's/[#&\\]/\\&/g')#g" "$t"
    fi
  done
fi

command -v fc-cache >/dev/null && fc-cache -f >/dev/null
echo "Installed. Backup of what was replaced: $BK"
echo "Next: adapt ~/.config/hypr/hyprland.lua (monitors, keyboard, autostart), then"
echo "      ~/.config/theme-switcher/switch-theme.sh Catppuccin   and log in to Hyprland."
