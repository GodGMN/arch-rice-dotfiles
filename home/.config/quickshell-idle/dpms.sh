#!/bin/sh
# Set the display to a definite state.
#
# The Lua Hyprland's hl.dsp.dpms() ignores its arguments and simply toggles:
# dpms("on") from an already-on screen turns it off. Calling it to "make sure
# the screen is awake" therefore blanks it. The only safe way to reach a known
# state is to read the current one and toggle only when it differs.
target="$1"   # on | off
[ -n "$target" ] || exit 1

if hyprctl monitors -j | grep -q '"dpmsStatus": *true'; then
    current=on
else
    current=off
fi

[ "$current" = "$target" ] && exit 0
hyprctl dispatch 'hl.dsp.dpms("toggle")' >/dev/null
