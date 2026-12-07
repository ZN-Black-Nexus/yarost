#!/usr/bin/env bash
# Renders the game under a virtual display (software GL) and saves a PNG.
# Usage: tools/screenshot.sh [out.png]
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/tools/godot/Godot_v4.7.2-stable_linux.x86_64}"
SHOT_OUT="${1:-/tmp/yarost_shot.png}" xvfb-run -a "$GODOT" --path . --rendering-driver opengl3 -s res://tools/screenshot.gd 2>&1 | grep -E "ERROR|img"
