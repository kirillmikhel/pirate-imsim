#!/bin/bash
# Build into build/<name>/. Usage: tools/export.sh [Web] [Windows] [Linux] [macOS]   (default: Web)
# The web build needs no threads, so it runs on itch.io without the SharedArrayBuffer option. Upload build/UnderDarkSail-web.zip.
cd "$(dirname "$0")/.."
mkdir -p build && touch build/.gdignore
tools/import.sh
declare -A OUT=([Web]=web/index.html [Windows]=windows/UnderDarkSail.exe [Linux]=linux/UnderDarkSail.x86_64 [macOS]=macos/UnderDarkSail.app)
for n in ${@:-Web}; do
  f=build/${OUT[$n]}; rm -rf "$(dirname $f)"; mkdir -p "$(dirname $f)"
  timeout 500 ~/bin/godot --path . --headless --export-release "$n" $f 2>&1 | grep -E -A3 "ERROR|WARNING"
  [ -s $f ] || [ -d $f ] || { echo "EXPORT FAILED: $n"; exit 1; }
  low=${n,,}; (cd build/$low && rm -f ../UnderDarkSail-$low.zip && zip -q -9 -r -y ../UnderDarkSail-$low.zip .)
  ls -la build/$low build/UnderDarkSail-$low.zip
done
