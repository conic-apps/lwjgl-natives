#!/bin/sh
# Conic LWJGL Natives
# Copyright 2022-2026 ConicMC developers. All rights reserved.
# SPDX-License-Identifier: GPL-3.0-only
#
# Clones LWJGL 3 and runs the Kotlin template generator on the fast native host
# so the FreeBSD arm64 VM only needs to run `clang` (avoiding OpenJDK 17
# QEMU-TCG SIGILL and cutting build time dramatically).

set -eu

LWJGL3_VERSION="${LWJGL3_VERSION:-3.3.6}"
WORK="$(pwd)/build/lwjgl3-freebsd-arm64"
mkdir -p "$WORK"

if [ ! -d "$WORK/src" ]; then
    git clone --depth 1 --branch "$LWJGL3_VERSION" https://github.com/LWJGL/lwjgl3.git "$WORK/src"
fi

cd "$WORK/src"

BINDING_FLAGS="
  -Dbinding.assimp=false
  -Dbinding.cuda=false
  -Dbinding.egl=false
  -Dbinding.fmod=false
  -Dbinding.freetype=true
  -Dbinding.glfw=true
  -Dbinding.harfbuzz=false
  -Dbinding.hwloc=false
  -Dbinding.jawt=true
  -Dbinding.jemalloc=true
  -Dbinding.ktx=false
  -Dbinding.libdivide=false
  -Dbinding.llvm=false
  -Dbinding.lmdb=false
  -Dbinding.lz4=false
  -Dbinding.meshoptimizer=false
  -Dbinding.msdfgen=false
  -Dbinding.nanovg=false
  -Dbinding.nfd=false
  -Dbinding.nuklear=false
  -Dbinding.odbc=false
  -Dbinding.openal=true
  -Dbinding.opencl=false
  -Dbinding.opengl=true
  -Dbinding.opengles=false
  -Dbinding.openxr=false
  -Dbinding.opus=false
  -Dbinding.par=false
  -Dbinding.rpmalloc=false
  -Dbinding.shaderc=false
  -Dbinding.spvc=false
  -Dbinding.stb=true
  -Dbinding.tinyexr=false
  -Dbinding.tinyfd=true
  -Dbinding.vulkan=false
  -Dbinding.xxhash=false
  -Dbinding.yoga=false
  -Dbinding.zstd=false
"

# shellcheck disable=SC2086
ant -Dplatform=freebsd -Dbuild.arch=arm64 -Dbuild.offline=false $BINDING_FLAGS compile-templates

# Verify generated C sources exist before entering the FreeBSD VM.
for dir in \
    modules/lwjgl/core/src/generated/c \
    modules/lwjgl/core/src/generated/c/freebsd \
    modules/lwjgl/opengl/src/generated/c \
    modules/lwjgl/stb/src/generated/c \
    modules/lwjgl/tinyfd/src/generated/c
do
    [ -d "$dir" ] || { printf 'error: expected generated C directory %s\n' "$dir" >&2; exit 1; }
done

printf '==> Prepared LWJGL %s generated C sources in %s/src\n' "$LWJGL3_VERSION" "$WORK"
