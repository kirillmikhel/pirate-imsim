#!/bin/bash
# Rebuild world/baked/world_data.res (terrain, towns, trees, noise). Needs python3 with numpy and scipy.
cd "$(dirname "$0")/.."
D=$(mktemp -d)
python3 world/bake/heights.py "$D" $1 || exit 1
xvfb-run -a -s "-screen 0 640x360x24" ~/bin/godot --path . --audio-driver Dummy --rendering-driver opengl3 --script res://world/bake/bake.gd -- "$D" 2>&1 | grep -v -E "^$|Godot Engine|OpenGL API|leaked|still in use"
rm -r "$D"; ls -la world/baked
