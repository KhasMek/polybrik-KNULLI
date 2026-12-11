#!/bin/sh
# Builds the desktop (64-bit, no synths) variant in a Debian 12 container and runs the host tests.
# The container stands in for a host compiler: Homebrew GCC and the macOS SDK drift apart.
#   platforms/sdl/knulli/test.sh
set -eu
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
IMAGE=polybrick-knulli-test
docker build -q -t "$IMAGE" -f "$ROOT/platforms/sdl/knulli/Dockerfile.test" "$ROOT/platforms/sdl/knulli" >/dev/null
docker run --rm -v "$ROOT":/src -e SDL_VIDEODRIVER=dummy -e SDL_AUDIODRIVER=dummy "$IMAGE" sh -euc '
    git config --global --add safe.directory /src
    # -include cstring: the firmware redeclares memcpy without noexcept (displayStructs.h); glibc
    # accepts that only when its own declaration came first.
    cmake -S platforms/sdl -B build-test -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_FLAGS="-include cstring" >/dev/null
    cmake --build build-test -j"$(nproc)" >build-test/build.log 2>&1 || { grep -B2 -A12 -m3 "error" build-test/build.log; echo "BUILD FAILED (build-test/build.log)"; exit 1; }
    fail=0
    for t in build-test/tests/*_test; do
        if (cd build-test/tests && "./$(basename "$t")" >/tmp/out.txt 2>&1); then echo "PASS $(basename "$t")"
        else echo "FAIL $(basename "$t")"; tail -5 /tmp/out.txt; fail=1; fi
    done
    exit $fail
'
