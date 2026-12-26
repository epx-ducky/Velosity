#!/bin/sh
# Richtet auf dem Mac das Streamen zur Quest ein: baut die OpenXR-Laufzeit OXRSys (MPL-2.0) nach .tools/oxrsys. Braucht Xcode und python3, ändert nichts am System.
set -e
cd "$(dirname "$0")/.."; R=$PWD; O=$R/.tools/oxrsys; mkdir -p "$O"; touch .tools/.gdignore
COMMIT=61bb451d0633ec3458fa0d18e835ab5c94386d3c # geprüfter Stand vom 14.12.2026, der Client auf der Brille muss dazu passen
[ -x "$O/venv/bin/cmake" ] || { python3 -m venv "$O/venv"; "$O/venv/bin/pip" install -q "cmake>=3.24,<4" ninja; }
[ -d "$O/src/.git" ] || { git init -q "$O/src"; git -C "$O/src" remote add origin https://github.com/demonixis/OXRSys; }
git -C "$O/src" fetch -q --depth 1 origin $COMMIT; git -C "$O/src" checkout -q $COMMIT
[ -d "$O/vulkan" ] || git clone -q --depth 1 --branch v1.4.341 https://github.com/KhronosGroup/Vulkan-Headers "$O/vulkan"
PATH="$O/venv/bin:$PATH"; export PATH
cmake -S "$O/src" -B "$O/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=arm64 -DOXRSYS_VULKAN_INCLUDE_DIR="$O/vulkan/include"
cmake --build "$O/build" --target oxrsys_runtime
ls -l "$O/build/runtime/oxrsys-runtime.json" "$O/build/runtime/liboxrsys-runtime.dylib"
echo "Fertig. Start: brille.command"
