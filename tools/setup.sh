#!/usr/bin/env bash
# Puts every tool this project needs on a fresh Ubuntu 24.04 machine (root, no graphics card).
# Usage: tools/setup.sh [engine|native|web|art] ...    no words = everything
set -e
GODOT=4.8-stable; JOLT=v5.5.0; GODOT_CPP=7d69bf214ce5f4bd2a75ce9047f606bdd536e679; EMSDK=6.0.12
git -C "$(dirname "$0")/.." config core.hooksPath tools/hooks # commits must name the part of the master prompt they serve
want() { [ -z "$ALL" ] && [[ " $W " != *" $1 "* ]] && return 1; echo "== $1"; }
apt-get update -qq >/dev/null 2>&1 || true # a fresh machine can hold a stale package list
W="$*"; [ -z "$W" ] && ALL=1
if want engine; then # the engine, its export templates, and software drawing for screenshots
  apt-get install -y -qq unzip xvfb mesa-vulkan-drivers libgl1-mesa-dri imagemagick >/dev/null
  mkdir -p /opt/godot ~/.local/share/godot/export_templates; cd /opt/godot; U=https://github.com/godotengine/godot/releases/download/$GODOT
  [ -x Godot_v${GODOT}_linux.x86_64 ] || { curl -sSfLO $U/Godot_v${GODOT}_linux.x86_64.zip; unzip -qo Godot_v${GODOT}_linux.x86_64.zip; rm *.zip; }
  ln -sf /opt/godot/Godot_v${GODOT}_linux.x86_64 /usr/local/bin/godot
  T=~/.local/share/godot/export_templates/${GODOT/-/.}; [ -d $T ] || { curl -sSfL -o t.tpz $U/Godot_v${GODOT}_export_templates.tpz; unzip -qo t.tpz; mv templates $T; rm t.tpz; }
fi
if want native; then # the physics, the Godot bindings, and the Windows compiler
  apt-get install -y -qq cmake g++ python3 mingw-w64 >/dev/null
  [ -d /opt/jolt ] || git clone -q --depth 1 -b $JOLT https://github.com/jrouwe/JoltPhysics /opt/jolt
  [ -d /opt/godot-cpp ] || { git clone -q https://github.com/godotengine/godot-cpp /opt/godot-cpp; git -C /opt/godot-cpp checkout -q $GODOT_CPP; }
fi
if want web; then
  [ -d /opt/emsdk ] || { git clone -q --depth 1 https://github.com/emscripten-core/emsdk /opt/emsdk; /opt/emsdk/emsdk install $EMSDK; /opt/emsdk/emsdk activate $EMSDK; }
fi
if want art; then # Blender as a Python library, and the CC0 human shapes
  apt-get install -y -qq python3-venv git-lfs >/dev/null
  [ -d /opt/bpy ] || { python3 -m venv /opt/bpy; /opt/bpy/bin/pip install -q bpy numpy scipy pillow; }
  [ -d /opt/mh ] || git clone -q --depth 1 https://github.com/makehumancommunity/makehuman /opt/mh
fi
echo "ready"
