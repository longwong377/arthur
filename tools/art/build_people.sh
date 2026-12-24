#!/usr/bin/env bash
# Rebuild every person. Two at a time: each one already uses several cores for the nearest-point search.
cd "$(dirname "$0")/../.."; PY=${BPY:-/opt/bpy/bin/python}
printf '%s\n' "${@:-roman_legionary roman_auxiliary briton_warrior briton_hillwoman}" | tr ' ' '\n' | xargs -P 2 -I{} $PY tools/art/people.py game/assets/people {}
