#!/bin/sh
# Velosity per Doppelklick starten (Profil Ultra, Vollbild). Esc beendet.
cd "$(dirname "$0")" || exit 1
[ -x .tools/godot/Godot.app/Contents/MacOS/Godot ] || sh tools/setup.sh || { echo "Einrichtung fehlgeschlagen."; read -r _; exit 1; }
# Nach jeder Änderung an den Dateien einmal importieren; ohne Änderung dauert das nur wenige Sekunden.
echo "Velosity startet. Beim ersten Mal werden Texturen vorbereitet, das dauert etwa eine Minute."
sh tools/run.sh --headless --import > /dev/null 2>&1
exec sh tools/run.sh --xr-mode off --fullscreen -- --novr "$@"
