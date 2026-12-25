#!/bin/sh
# Plays the game without a picture from a dev script (commands: game/scripts/dev.gd) and prints the last lines.
# KIND=river SITE=6 TMO=580 N=25 tools/look/dev.sh "week:1;until:fort;frames:2;live:1;frames:2;hours:3;quit"
cd "$(dirname "$0")/../../game" || exit 1
# Several can run side by side: each keeps its own saves
export DIR="${DIR:-/tmp}" DEV="$1" XDG_DATA_HOME="${XDG_DATA_HOME:-$(mktemp -d)}"; timeout "${TMO:-100}" godot --headless --audio-driver Dummy . 2>&1 | tail -"${N:-40}"
