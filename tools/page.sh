#!/usr/bin/env bash
# Prepares the browser build for a host that takes files up to 32 MB: the engine goes up in pieces. Usage: tools/page.sh   result in build/page
set -e; cd "$(dirname "$0")/.."; rm -rf build/page; mkdir -p build/page; cp build/web/index.html build/web/index.js build/web/index.wasm build/web/index.pck build/web/*.worklet.js build/web/lamp.web.wasm build/web/index.icon.png build/page/
split -n 2 -d -a 1 --additional-suffix=.bin build/web/index.side.wasm build/page/engine
python3 - <<'P'
p='build/page/index.html';s=open(p).read()
s=s.replace("<script src=\"index.js\"></script>","<script>window.LAMP_PIECES = {'index.side.wasm': ['engine0.bin', 'engine1.bin']}</script>\n<script src=\"index.js\"></script>",1); assert 'LAMP_PIECES =' in s; open(p,'w').write(s)
P
cp Docs/shots/cover.jpg build/page/; cp Docs/shots/cover.jpg build/web/; ls -la build/page | awk '{print $5,$9}'
