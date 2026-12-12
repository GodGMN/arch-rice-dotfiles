#!/usr/bin/env bash
# Simulate a hotplug with a stale output list followed by a transient IPC error.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp PATH="$tmp/bin:$PATH"
mkdir -p "$tmp/bin" "$tmp/.config/kitty" "$tmp/theme"
touch "$tmp/theme/kitty.conf" "$tmp/theme/wallpaper.jpg"
ln -s "$tmp/theme/kitty.conf" "$tmp/.config/kitty/current-theme.conf"
cat > "$tmp/bin/hyprctl" <<'STUB'
#!/bin/sh
echo '[{"name":"eDP-1"},{"name":"DP-1"}]'
STUB
cat > "$tmp/bin/awww" <<'STUB'
#!/bin/sh
echo "$1" >> "$HOME/calls"
case "$1" in
    query)
        if [ ! -f "$HOME/ready" ]; then
            touch "$HOME/ready"
            echo '{"":[{"name":"eDP-1"},{"name":"OLD"}]}'
        else
            echo '{"":[{"name":"eDP-1"},{"name":"DP-1"}]}'
        fi ;;
    img)
        [ "$2" = "$HOME/theme/wallpaper.jpg" ] || exit 1
        if [ ! -f "$HOME/retried" ]; then touch "$HOME/retried"; exit 1; fi ;;
    restore) ;;
    *) exit 1 ;;
esac
STUB
chmod +x "$tmp/bin/"*
home/.local/bin/wallpaper-restore
[[ $(paste -sd' ' "$tmp/calls") == 'query query img query img' ]]
rm "$tmp/theme/wallpaper.jpg" "$tmp/calls"
home/.local/bin/wallpaper-restore
[[ $(paste -sd' ' "$tmp/calls") == 'query restore' ]]
echo 'PASS hotplug waits for the correct outputs, retries failed paints and falls back to the cache'
