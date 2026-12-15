#!/bin/sh
# Builds the static armhf tracker-sdl in the Debian 11 container. Runs on macOS and Linux hosts.
#   platforms/sdl/knulli/build.sh            -> build-knulli/app/tracker-sdl, build-knulli/psyn/CHIP.psyn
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
# The CHIP synth engine: upstream ships it as source only (synth-plugin-sdk). It is built for the
# Cortex-M7 like the factory plugins, with the bare-metal compiler in the Debian 12 test image
# (the SDK needs C++20; Debian 11 has GCC 8 for arm-none-eabi). OXIDE is not built: with it on the
# card the firmware crashes at start in this port (PatchImpl::getParamFinalValue, null patch).
docker build -q -t polybrick-knulli-test -f "$ROOT/platforms/sdl/knulli/Dockerfile.test" "$ROOT/platforms/sdl/knulli" >/dev/null
docker run --rm -v "$ROOT":/src polybrick-knulli-test sh -euc '
    make -s -C tracker-ce/synth-plugin-sdk BUILD_DIR=/src/build-knulli/psyn /src/build-knulli/psyn/CHIP.psyn
    [ "$(head -c 4 build-knulli/psyn/CHIP.psyn)" = PSYN ]
'
