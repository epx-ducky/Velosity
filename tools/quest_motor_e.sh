#!/bin/sh
# Kopiert den gekauften Motorsound E vom Rechner in den eigenen Ordner der App auf der Quest. Er landet nie im Spielpaket oder im Repo.
# Vorher Velosity einmal starten, damit die App ihren Ordner anlegt: sh tools/quest_motor_e.sh [Pfad zu adb]
set -e
cd "$(dirname "$0")/.."
ADB=${1:-adb}
TO=/sdcard/Android/data/com.epxducky.velosity/files/Documents/private_audio
for f in engine_e.json engine_e.wav; do [ -s "private_audio/$f" ] || { echo "private_audio/$f fehlt"; exit 1; }; done
"$ADB" shell mkdir -p "$TO"
for f in engine_e.json engine_e.wav; do
	"$ADB" push "private_audio/$f" "$TO/$f"
	a=$(wc -c < "private_audio/$f" | tr -d ' '); b=$("$ADB" shell stat -c %s "$TO/$f" | tr -d '\r ')
	[ "$a" = "$b" ] || { echo "$f unvollständig: $b statt $a Bytes"; exit 1; }
done
echo "Motorsound E liegt auf der Brille. Velosity ganz beenden und neu starten."
