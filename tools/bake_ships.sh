#!/bin/bash
# Builds the ship meshes with baked contact shadows into assets/ships/. Run after changing layouts.gd or ship/model/.
cd "$(dirname "$0")/.."
T=280 tools/play.sh tools/bake_ships.gd main.tscn && tools/import.sh
