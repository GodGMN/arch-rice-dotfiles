#!/bin/sh
# Quickshell loads compiled .qsb files, not raw GLSL, so blob.frag has to be
# baked whenever it changes. Running this from the shell's own launch command
# means editing the shader is all that is ever required.
set -e
dir="$(dirname "$0")/shaders"
qsb="/usr/lib/qt6/bin/qsb"
[ -x "$qsb" ] || qsb="$(command -v qsb || true)"
[ -n "$qsb" ] || { echo "qsb not found (install qt6-shadertools)" >&2; exit 0; }

for src in "$dir"/*.frag "$dir"/*.vert; do
    [ -e "$src" ] || continue
    out="$src.qsb"
    if [ ! -e "$out" ] || [ "$src" -nt "$out" ]; then
        "$qsb" --qt6 -o "$out" "$src"
        echo "baked $(basename "$out")"
    fi
done
