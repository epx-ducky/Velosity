#!/bin/sh
# Startet Godot im Projekt; Nutzerdaten bleiben in .tools/home. Weitere Argumente siehe README.
cd "$(dirname "$0")/.." && HOME="$PWD/.tools/home" exec .tools/godot/Godot.app/Contents/MacOS/Godot --path . "$@"
