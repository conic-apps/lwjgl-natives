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

ant -Dplatform=freebsd -Dbuild.arch=arm64 -Dbuild.offline=false compile-templates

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
