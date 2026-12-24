#!/bin/sh
# Startet Godot im Projekt; Nutzerdaten bleiben in .tools/home. Weitere Argumente siehe README.
cd "$(dirname "$0")/.." || exit 1
godot=.tools/godot/Godot.app/Contents/MacOS/Godot; [ -x "$godot" ] || godot=$(ls .tools/godot/Godot_v*linux.x86_64)
HOME="$PWD/.tools/home" exec "$godot" --path . "$@"
