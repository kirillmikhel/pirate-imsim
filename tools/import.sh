#!/bin/bash
# Run after adding class_name scripts or assets. Serialised so parallel agents do not collide.
cd "$(dirname "$0")/.."
flock /tmp/godot_import.lock timeout 200 ~/bin/godot --path . --headless --import 2>&1 | grep -E "ERROR|Error" | head -30
