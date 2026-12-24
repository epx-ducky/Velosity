#!/bin/sh
# Velosity per Doppelklick starten (Profil Ultra, Vollbild). Esc beendet.
cd "$(dirname "$0")" || exit 1
[ -x .tools/godot/Godot.app/Contents/MacOS/Godot ] || sh tools/setup.sh || { echo "Einrichtung fehlgeschlagen."; read -r _; exit 1; }
# Cloud-Abgleiche legen alte Fassungen als "name 2.gd" daneben, Godot lädt sie dann statt der neuen. Kopien beiseitelegen, nichts löschen.
find README.md data docs scripts shaders tests assets tools . -maxdepth 3 -name "* [2-9].*" -type f -not -path "./.*" 2>/dev/null | while read -r f; do
	n=$(printf '%s' "$f" | sed -E 's/ [2-9]\././'); [ -e "$n" ] || continue
	mkdir -p ".tools/duplikate/$(dirname "$f")" && mv "$f" ".tools/duplikate/$f"
done
# Nach jeder Änderung an den Dateien einmal importieren; ohne Änderung dauert das nur wenige Sekunden.
echo "Velosity startet. Beim ersten Mal werden Texturen vorbereitet, das dauert etwa eine Minute."
sh tools/run.sh --headless --import > /dev/null 2>&1
exec sh tools/run.sh --xr-mode off --fullscreen -- --novr "$@"
