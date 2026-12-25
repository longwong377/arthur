#!/usr/bin/env bash
# The same as see.sh without any picture: quick, for checking what happens. Example, a week walked into a fight at the fort and out again:
#   SITE=61 SEED=5 QUALITY=low TMO=280 tools/look/logic.sh "week:0;until:fort;frames:6;auto;wait:240;status;fates;morning;quit"
cd "$(dirname "$0")/../../game"; export DIR="${OUT:-$PWD/../build/shots}" DEV="$1"; timeout ${TMO:-55} godot --headless --audio-driver Dummy . 2>&1 | grep -E "ERROR|at: |   -- ms|ms per" | awk '!x[$0]++' | head -${LINES_MAX:-40}
