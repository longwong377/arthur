#!/bin/sh
# Whole weeks lived in the game with nobody's hands on the controls, several at once, each with its own saves and its own log in $OUT.
#   OUT=/tmp/weeks tools/look/weeks.sh river:6:1 stone:11:0      kind:seed of the place:side (0 Roman, 1 Briton). "any" leaves the kind to the seed
# RELOAD=1 leaves the game and comes back every morning. WEEK='{"rank":4,"size":"full"}' sets how it begins. HOW="live:48" does only two days. Logs can be read while it runs.
cd "$(dirname "$0")/../../game" || exit 1
OUT="${OUT:-/tmp/weeks}"; mkdir -p "$OUT"
for w in "$@"; do
  k=${w%%:*}; r=${w#*:}; s=${r%%:*}; d=${r#*:}; [ "$k" = any ] && k=""
  ( KIND=$k SITE=$s SEED=$s STEPS="${STEPS:-30}" XDG_DATA_HOME="$OUT/saves_$w" DEV="week:$d;frames:2;${HOW:-live};frames:2;status;quit" timeout "${TMO:-3000}" godot --headless --audio-driver Dummy . > "$OUT/$w.log" 2>&1; echo "$w ended: $?" ) &
done; wait
