#!/bin/sh
# Set every display to a definite DPMS state: dpms.sh on | off
#
# hl.dsp.dpms("on") with a *string* argument is ignored by the Lua bindings and
# means "toggle", and toggle flips each monitor on its own. The old workaround
# (read "any monitor on?", toggle only if different) broke with mixed states:
# after a night blanked, one monitor had woken by itself, so "on" saw it and
# did nothing, leaving the other three dark (2026-12-06). The *table* form
# {action = "on"|"off"} sets every monitor explicitly; repeating it is a no-op.
case "$1" in
    on|off) ;;
    *) exit 1 ;;
esac
hyprctl dispatch "hl.dsp.dpms({action=\"$1\"})" >/dev/null
