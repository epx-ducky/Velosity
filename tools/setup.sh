#!/bin/sh
# Lädt Godot 4.8, das OpenXR-Plugin und (optional, "android") Export-Templates und JDK 17 nach .tools/.
# Das Android SDK lädt dieses Skript nicht: Seine Lizenz musst du selbst annehmen (siehe README).
set -e
cd "$(dirname "$0")/.."; mkdir -p .tools/dl .tools/home addons; touch .tools/.gdignore; D=.tools/dl
G=https://github.com/godotengine/godot/releases/download/4.8-stable
get() { [ -f "$D/$2" ] || curl -fL --retry 5 -o "$D/$2" "$1"; }
get $G/SHA512-SUMS.txt SHA512-SUMS.txt
get $G/Godot_v4.8-stable_macos.arm64.zip Godot_v4.8-stable_macos.arm64.zip
(cd $D && grep ' Godot_v4.8-stable_macos.arm64.zip$' SHA512-SUMS.txt | shasum -a 512 -c)
[ -d .tools/godot ] || { mkdir .tools/godot; unzip -q $D/Godot_v4.8-stable_macos.arm64.zip -d .tools/godot; touch .tools/godot/_sc_; }
get https://github.com/GodotVR/godot_openxr_vendors/releases/download/5.2.1-stable/godotopenxrvendorsaddon.zip godotopenxrvendorsaddon.zip
[ -d addons/godotopenxrvendors ] || { unzip -q $D/godotopenxrvendorsaddon.zip -d .tools/vendors; cp -R .tools/vendors/asset/addons/godotopenxrvendors addons/; }
if [ "$1" = android ]; then
	get $G/Godot_v4.8-stable_export_templates.tpz templates.tpz
	T=.tools/godot/editor_data/export_templates/4.8.stable
	[ -d "$T" ] || { mkdir -p "$T"; unzip -qj $D/templates.tpz -d "$T"; }
	J=https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.21.1%2B2/OpenJDK17U-jdk_aarch64_mac_hotspot_17.0.21.1_2.tar.gz
	get $J jdk17.tar.gz
	echo "2a88ccb044a8fb00957be93245da6357c11b55717511509d147cbcc5d93b2109  $D/jdk17.tar.gz" | shasum -a 256 -c
	[ -d .tools/jdk ] || { mkdir .tools/jdk; tar xzf $D/jdk17.tar.gz -C .tools/jdk; }
fi
echo "Fertig. Start: sh tools/run.sh"
