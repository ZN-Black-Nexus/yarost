#!/usr/bin/env bash
# Exports release builds. Needs Godot export templates installed for the Godot version.
# Usage: tools/export.sh [preset...]   (default: all presets)
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/tools/godot/Godot_v4.7.2-stable_linux.x86_64}"
presets=("$@"); [ ${#presets[@]} -eq 0 ] && presets=("Linux x86_64" "Linux arm64" "Windows x86_64")
mkdir -p build/linux-x86_64 build/linux-arm64 build/windows-x86_64
"$GODOT" --headless --path . --import >/dev/null 2>&1
rc=0
for p in "${presets[@]}"; do
  echo "== $p"
  "$GODOT" --headless --path . --export-release "$p" 2>&1 | grep -E "ERROR|rror" && rc=1
done
exit $rc
