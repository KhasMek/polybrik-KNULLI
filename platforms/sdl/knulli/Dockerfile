# Build container for the 32-bit (armhf, static) KNULLI binary.
# Debian 11 ships GCC 10 as its armhf cross compiler, the compiler generation of Polyend's synth
# archives, and a static glibc 2.31 whose minimum kernel (3.2) is below the Brick's 4.9.191.
FROM --platform=linux/arm64 debian:11
# Debian 11 has left the live mirrors: install from a fixed snapshot, which also pins the toolchain.
RUN printf 'deb http://snapshot.debian.org/archive/debian/20260601T000000Z bullseye main\ndeb http://snapshot.debian.org/archive/debian-security/20260601T000000Z bullseye-security main\n' > /etc/apt/sources.list \
    && apt-get -o Acquire::Check-Valid-Until=false update && apt-get install -y --no-install-recommends \
        g++-10-arm-linux-gnueabihf gcc-10-arm-linux-gnueabihf libc6-dev-armhf-cross binutils-arm-linux-gnueabihf \
        make curl ca-certificates perl bzip2 xz-utils file git gawk \
    && rm -rf /var/lib/apt/lists/* \
    && for t in gcc g++; do ln -s /usr/bin/arm-linux-gnueabihf-$t-10 /usr/local/bin/arm-linux-gnueabihf-$t; done
# The build needs CMake 3.24 or newer (LINK_GROUP); Debian 11 has 3.18.
RUN curl -fsSL -o /tmp/cmake.tgz https://github.com/Kitware/CMake/releases/download/v3.28.6/cmake-3.28.6-linux-aarch64.tar.gz \
    && echo "7909cc2128ce9442c63ce674a0bfb0e4f4ce04cef667d887e15ad5670d594ba7  /tmp/cmake.tgz" | sha256sum -c - \
    && tar xzf /tmp/cmake.tgz -C /usr/local --strip-components=1 && rm /tmp/cmake.tgz
ENV T32_PREFIX=arm-linux-gnueabihf- T32_GLIBC=sysroot
WORKDIR /src
