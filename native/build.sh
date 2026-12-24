#!/usr/bin/env bash
# Builds the native library. Usage: native/build.sh [linux|windows|web|tests] ...
set -e
cd "$(dirname "$0")"
B="${LAMP_BUILD_DIR:-/opt/lamp-build}"
for t in "${@:-linux}"; do
  case $t in
    linux)   cmake -S . -B $B/linux -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release >/dev/null ; cmake --build $B/linux --target lamp -j4 ;;
    windows) cmake -S . -B $B/windows -DCMAKE_TOOLCHAIN_FILE=$PWD/mingw.cmake -DCMAKE_BUILD_TYPE=Release >/dev/null ; cmake --build $B/windows --target lamp -j4 ;;
    web)     source "${EMSDK_DIR:-/opt/emsdk}/emsdk_env.sh" >/dev/null 2>&1
             emcmake cmake -S . -B $B/web -DCMAKE_BUILD_TYPE=Release >/dev/null ; cmake --build $B/web --target lamp -j4 ;;
    tests)   cmake -S . -B $B/tests -DLAMP_EXT=OFF -DLAMP_TESTS=ON -DCMAKE_BUILD_TYPE=Release >/dev/null ; cmake --build $B/tests --target lamp_tests -j4 ;;
  esac
done
