#!/usr/bin/env bash
# Whole nights with nobody playing, to see who wins: tools/look/nights.sh <first seed> <how many>. Three at a time, so that one core stays free.
cd "$(dirname "$0")/../.."; T="${LAMP_BUILD_DIR:-/opt/lamp-build}/tests/lamp_tests"; O=$(mktemp -d); trap 'rm -rf $O' EXIT; cp $T $O/t; : > $O/all
seq $1 $(($1+$2-1)) | xargs -P ${P:-3} -I{} sh -c "stdbuf -oL timeout ${TMO:-170} $O/t game night:{}-\$(({}+1)) 2>&1 | grep 'seed \|FAIL\|bad body' >> $O/all || echo '  seed {}: not finished in time' >> $O/all"
cat $O/all; awk '/ROMANS/{r++} /BRITONS/{b++} /nobody|not finished/{n++} END{printf "Romans %d, Britons %d, unfinished %d\n",r,b,n}' $O/all
