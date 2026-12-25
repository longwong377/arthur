#!/usr/bin/env bash
# Rebuild people from people.json: everybody, or only the names given. One at a time: each takes about 20 seconds and 2.5 GB.
cd "$(dirname "$0")/../.."; PY=${BPY:-/opt/bpy/bin/python}
[ $# -gt 0 ] || set -- $(python3 -c "import json; print(*[k for k in json.load(open('tools/art/people.json')) if k[0] != '_'])")
for n in "$@"; do $PY tools/art/people.py "${OUT:-game/assets/people}" "$n" || echo "FAILED $n"; done
