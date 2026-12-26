#!/bin/sh
# Velosity rechnet auf dem Mac, das Bild geht zur Quest. Vorher einmal: sh tools/brille_einrichten.sh, und die App OXRSys auf der Brille.
cd "$(dirname "$0")" || exit 1
J="$PWD/.tools/oxrsys/build/runtime/oxrsys-runtime.json"; [ -f "$J" ] || { echo "Erst einrichten: sh tools/brille_einrichten.sh"; exit 1; }
C="$PWD/.tools/home/Library/Application Support/OXRSys"; mkdir -p "$C" && cp tools/oxrsys.toml "$C/oxrsys-runtime.toml"
# adb nur benutzen, nie beenden: sonst fragt die Brille wieder nach der Freigabe
A=${VELOSITY_ADB:-$(command -v adb || find .tools ../../.tools -maxdepth 5 -name adb -type f 2>/dev/null | head -1)}
if [ -n "$A" ] && "$A" get-state > /dev/null 2>&1; then
	for p in 9944 9945 9946 9948; do "$A" reverse tcp:$p tcp:$p > /dev/null; done
	"$A" shell am start -n net.demonixis.oxrsys.android/com.oculus.NativeActivity > /dev/null 2>&1 && echo "Kabel erkannt, OXRSys auf der Brille gestartet."
else echo "Keine Brille am Kabel: In der Brille die App OXRSys öffnen, beide Geräte im selben WLAN."; fi
sh tools/run.sh --headless --xr-mode off --import > /dev/null 2>&1
XR_RUNTIME_JSON="$J" exec sh tools/run.sh --xr-mode on --windowed --resolution 960x540 "$@"
