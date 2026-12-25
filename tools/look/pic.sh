#!/bin/sh
# Quick pictures on a machine with no graphics card: KIND=river OUT=/some/dir tools/look/pic.sh <site seed> "<dev script with shot:name>"
SITE="${1:-4657}" RES=960x540 QUALITY=low TMO=580 OUT="${OUT:-/tmp/shots}" timeout 585 "$(dirname "$0")/see.sh" "$2" --rendering-method gl_compatibility
