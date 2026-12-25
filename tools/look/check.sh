#!/usr/bin/env bash
# Script errors, in a few seconds. A new class_name needs "godot --headless --import" once before other scripts can see it.
cd "$(dirname "$0")/../../game"; r=$(timeout 25 godot --headless --check-only -s main.gd 2>&1 | grep -A1 "SCRIPT ERROR"); [ -z "$r" ] && exit 0
for f in scripts/*.gd; do timeout 20 godot --headless --check-only -s $f 2>&1 | grep -A1 "Parse Error" | grep -v "Could not\|main.gd" | head -3; done; exit 1
