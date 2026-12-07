#!/usr/bin/env bash
# Headless test runner. Set GODOT to override the binary path.
cd "$(dirname "$0")"
GODOT="${GODOT:-$HOME/tools/godot/Godot_v4.7.2-stable_linux.x86_64}"
"$GODOT" --headless --path . --import >/dev/null 2>&1
out=$("$GODOT" --headless --path . -s res://tests/run_tests.gd 2>&1); code=$?
echo "$out"
if echo "$out" | grep -qE "SCRIPT ERROR|ERROR:|Parse Error"; then echo "ENGINE ERRORS FOUND"; exit 1; fi
exit $code
