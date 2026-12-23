#!/bin/bash
# Usage: tools/play.sh tests/foo.gd [--shots] [scene.tscn]
# Default is headless and as fast as the CPU allows. --shots renders with software GL so p.shot() works.
# Always prints script errors. Exit code is non-zero if a check failed or a script error appeared.
cd "$(dirname "$0")/.."
P=$1; shift; SC=main.tscn; MODE=headless
for a in "$@"; do case $a in --shots) MODE=shots;; *) SC=$a;; esac; done
LOG=$(mktemp)
if [ $MODE = headless ]; then
  timeout ${T:-170} ~/bin/godot --path . --headless --fixed-fps ${FPS:-60} res://$SC -- --probe=res://$P >$LOG 2>&1; RC=$?
else
  timeout ${T:-290} xvfb-run -a -s "-screen 0 1280x720x24" ~/bin/godot --path . --audio-driver Dummy --rendering-driver opengl3 --fixed-fps ${FPS:-20} --resolution ${RES:-960x540} res://$SC -- --probe=res://$P >$LOG 2>&1; RC=$?
fi
grep -v -E "^$|Godot Engine|OpenGL API|ALSA|leaked at exit|still in use at exit" $LOG | head -${LINES_MAX:-80}
grep -q -E "SCRIPT ERROR|Parse Error" $LOG && RC=3
echo "exit $RC"; exit $RC
