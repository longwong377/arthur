#!/usr/bin/env bash
# The whole automatic test suite, about four minutes on four cores. Usage: tools/test.sh [quick]
cd "$(dirname "$0")/.."; T="${LAMP_BUILD_DIR:-/opt/lamp-build}/tests/lamp_tests"; O=$(mktemp -d); trap 'rm -rf $O' EXIT
native/build.sh tests > $O/build.log 2>&1 || { grep -A3 error $O/build.log; exit 1; }
four() { local i=0; for a in "$@"; do $T game $a > $O/$i.txt 2>&1 & i=$((i+1)); done; wait; cat $O/[0-9].txt; rm -f $O/[0-9].txt; }
{ four country:1-9 country:9-17 country:17-25 country:25-33; four "swing stand edge whole takeup hands" "props same idle:30-1" crowd:0-4 crowd:10-14; four homes:1-13 raid:0-4 weekfall:1-61 "weekmine:1-41 weekheld weekafoot weeksack"; four sites:1-41 "gate frame works turns ditch:13-25 river:3-5" walls:1-1 walls:4-4; four "roll kit" everyone close "pots trap stage:1-4"; four hero:1-11 hero:11-21 "shoot drawn" "scars roof"; four "stroll:61-63" "crew:61-62" "crew:72-73 crew:84-85" "walls:6-1 walls:6-2 walls:6-3"; four mailed:0-10 self:0-6; [ "$1" = quick ] || { four crowd:1000-1007 crowd:1007-1014 crowd:1014-1021 crowd:1021-1028; four walls:2-2 walls:3-3 walls:5-5 sites:400-500; four night:60-61 night:63-64 night:66-67 night:70-71; four falls:250-0 falls:250-1 falls:250-2 falls:250-3; four skill:40-49 skill:49-58 skill:58-67 skill:67-76; four skill:100-109 skill:109-118 skill:118-127 skill:127-136; }; } 2>/dev/null | tee $O/all.txt | grep -vE "^(SKILL|CROWD|skill:|crowd:)"
awk '/^SKILL/{w+=$2;n+=$3;d+=$4} /^CROWD/{c+=$2;m+=$3} /  FAIL/{f++} /  PASS/{p++}
 function say(ok, words) { if (ok) { p++; print "  PASS " words } else { f++; print "  FAIL " words } }
 END { if (n) { r = 100*w/(n-d); say(r >= 90, sprintf("good beats clumsy %d of %d decided (%.0f%%), %d undecided", w, n-d, r, d)) }
       say(c*2 > m, sprintf("two clumsy beat a good one standing still %d of %d", c, m)); printf "\n%d passed, %d failed\n", p, f; exit f > 0 }' $O/all.txt
