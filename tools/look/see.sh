#!/usr/bin/env bash
# Runs the game with a DEV script (game/scripts/dev.gd) and saves the pictures it takes. Usage:
#   SITE=61 MOOD=storm_night QUALITY=low RES=1280x720 tools/look/see.sh "wait:4;shot:yard;quit" [engine options]
# Pictures land in $OUT (build/shots unless you name another place). SITE is the seed of the place, SEED that of the luck, TMO the most seconds to wait.
# Two or three pictures in one run are enough: the processor draws them. Add --rendering-method gl_compatibility for quick ones.
cd "$(dirname "$0")/../.."; export DIR="${OUT:-$PWD/build/shots}" DEV="$1"; shift; mkdir -p "$DIR"; cd game; R=${RES:-960x540}; N=$(grep -o 'shot:[a-z0-9_]*' <<< "$DEV" | cut -d: -f2)
for n in $N; do rm -f "$DIR/$n.png"; done
if B=$(timeout 60 godot --headless --check-only -s res://main.gd 2>&1 | grep -A1 "Parse Error" | head -6) && [ -n "$B" ]; then echo "$B"; exit 1; fi # a script that does not parse would only sit there
timeout ${TMO:-115} xvfb-run -a -s "-screen 0 ${R}x24" godot --audio-driver Dummy --resolution $R "$@" . 2>&1 | grep -E "ERROR|at: |WARN|renderer|   -- ms|ms per" | grep -v "GDScript::\|backtrace" | awk '!x[$0]++' | head -${LINES_MAX:-20}
for n in $N; do [ -f "$DIR/$n.png" ] && echo "$DIR/$n.png" || echo "NO PICTURE $n"; done
