#!/bin/sh
# Builds the static armhf tracker-sdl in the Debian 11 container. Runs on macOS and Linux hosts.
#   platforms/sdl/knulli/build.sh            -> build-knulli/app/tracker-sdl
set -eu
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
IMAGE=polybrick-knulli-build
docker build -q -t "$IMAGE" "$ROOT/platforms/sdl/knulli" >/dev/null
docker run --rm -v "$ROOT":/src "$IMAGE" sh -euc '
    git config --global --add safe.directory /src
    sh platforms/sdl/t32/deps.sh build-knulli
    cmake -S platforms/sdl -B build-knulli/app -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_TOOLCHAIN_FILE=/src/platforms/sdl/cmake/t32-armhf.cmake -DT32_DEPS=/src/build-knulli/deps
    cmake --build build-knulli/app -j"$(nproc)"
    file build-knulli/app/tracker-sdl
    file build-knulli/app/tracker-sdl | grep -q "ELF 32-bit.*ARM.*statically linked"
'
