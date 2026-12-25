#!/usr/bin/env bash
# Builds the native library. Usage: native/build.sh [linux|windows|web|tests] ...
set -e
cd "$(dirname "$0")"
B="${LAMP_BUILD_DIR:-/opt/lamp-build}"
conf() { # set a build up only when files were added or the settings changed. Setting up rewrites the engine's interface file, and with a new date on it all of the bindings would compile again
  local d=$1 n k; shift; n="$(ls sim/*.cpp ext/*.cpp tests/*.cpp; cat CMakeLists.txt build_profile.json) $PWD"; n=$(sha1sum <<< "$n"); [ "$(cat $d/.lamp 2>/dev/null)" = "$n" ] && return 0
  k=$d/godot-cpp/extension_api.json; [ -f $k ] && cp -p $k $d/api.keep
  "$@" -S . -B $d -DCMAKE_BUILD_TYPE=Release >/dev/null; [ -f $d/api.keep ] && cmp -s $k $d/api.keep && cp -p $d/api.keep $k; echo "$n" > $d/.lamp
}
for t in "${@:-linux}"; do
  case $t in
    linux)   conf $B/linux cmake -G "Unix Makefiles" ; cmake --build $B/linux --target lamp -j4 ;;
    windows) conf $B/windows cmake -DCMAKE_TOOLCHAIN_FILE=$PWD/mingw.cmake ; cmake --build $B/windows --target lamp -j4 ;;
    web)     source "${EMSDK_DIR:-/opt/emsdk}/emsdk_env.sh" >/dev/null 2>&1
             conf $B/web emcmake cmake ; cmake --build $B/web --target lamp -j4 ;;
    tests)   conf $B/tests cmake -DLAMP_EXT=OFF -DLAMP_TESTS=ON ; cmake --build $B/tests --target lamp_tests -j4 ;;
  esac
done
