#!/usr/bin/env bash
# Builds the native library and exports the game. Usage: tools/pack.sh [windows|linux|web] ...   results in build/
set -e; cd "$(dirname "$0")/.."; [ $# = 0 ] && set -- windows linux web
for t in "$@"; do
  native/build.sh $t > /dev/null; mkdir -p build/$t; n=$(echo "${t:0:1}" | tr a-z A-Z)${t:1}
  f=$(grep -oE "build/$t/[^\"]+" game/export_presets.cfg | head -1); godot --headless --path game --export-release "$n" "../$f" 2>&1 | grep -E "^(ERROR|SCRIPT ERROR)" || true
  [ -s "$f" ] || { echo "$t: nothing came out"; exit 1; }; du -sh build/$t
done
