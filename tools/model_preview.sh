#!/usr/bin/env bash
# Usage: FILES=res://a.fbx,res://b.fbx [ANIMS=..] tools/model_preview.sh out.png
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/tools/godot/Godot_v4.7.2-stable_linux.x86_64}"
SHOT_OUT="${1:-/tmp/preview.png}" xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s res://tools/model_preview.gd 2>&1 | grep -E "SCRIPT ERROR|Parse" ; true
