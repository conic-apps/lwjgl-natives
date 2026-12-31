#!/bin/sh
# Conic LWJGL Natives
# Copyright 2022-2026 ConicMC developers. All rights reserved.
# SPDX-License-Identifier: GPL-3.0-only
#
# Builds LWJGL 2 native shared libraries and packages a Maven-layout
# `lwjgl-platform-2.9.4-nightly-20150209-natives-<target>.jar`.
#
# Usage:
#   sh scripts/build-lwjgl2.sh <linux-arm64|linux-arm32|freebsd-x64|freebsd-arm64> [out-maven-dir]

set -eu

TARGET="${1:?expected target: linux-arm64|linux-arm32|freebsd-x64|freebsd-arm64}"
OUT_MAVEN="${2:-$(pwd)/dist/maven}"
LWJGL2_VERSION="2.9.4-nightly-20150209"
LWJGL2_REPO="https://github.com/LWJGL/lwjgl.git"
LWJGL2_REF="lwjgl2.9.3"

WORK="$(pwd)/build/lwjgl2-${TARGET}"
mkdir -p "$WORK" "$OUT_MAVEN"
OUT_MAVEN="$(cd "$OUT_MAVEN" && pwd)"

ANT_BIT_FLAG=""
case "$TARGET" in
    linux-arm64)
        CLASSIFIER="natives-linux-arm64"
        LWJGL_SO="liblwjgl64.so"
        OPENAL_SO="libopenal64.so"
        ANT_BIT_FLAG="-Dbuild.64bit.only=1"
        OPENAL_CANDIDATES="/usr/lib/aarch64-linux-gnu/libopenal.so.1 /usr/lib64/libopenal.so.1 /usr/lib/libopenal.so.1"
        ;;
    linux-arm32)
        CLASSIFIER="natives-linux-arm32"
        LWJGL_SO="liblwjgl.so"
        OPENAL_SO="libopenal.so"
        ANT_BIT_FLAG="-Dbuild.32bit.only=1"
        OPENAL_CANDIDATES="/usr/lib/arm-linux-gnueabihf/libopenal.so.1 /usr/lib/libopenal.so.1"
        ;;
    freebsd-x64)
        CLASSIFIER="natives-freebsd"
        LWJGL_SO="liblwjgl64.so"
        OPENAL_SO="libopenal64.so"
        ANT_BIT_FLAG="-Dbuild.64bit.only=1"
        OPENAL_CANDIDATES="/usr/local/lib/libopenal.so.1 /usr/local/lib/libopenal.so"
        ;;
    freebsd-arm64)
        CLASSIFIER="natives-freebsd-arm64"
        LWJGL_SO="liblwjgl64.so"
        OPENAL_SO="libopenal64.so"
        ANT_BIT_FLAG="-Dbuild.64bit.only=1"
        OPENAL_CANDIDATES="/usr/local/lib/libopenal.so.1 /usr/local/lib/libopenal.so"
        ;;
    *)
        printf 'error: unsupported target %s\n' "$TARGET" >&2
        exit 1
        ;;
esac

if [ ! -d "$WORK/src" ]; then
    git clone --depth 1 --branch "$LWJGL2_REF" "$LWJGL2_REPO" "$WORK/src"
fi

cd "$WORK/src"

# Patch LWJGL 2 Ant build scripts for ARM JDK library paths and modern linkers.
case "$TARGET" in
    linux-arm64)
        sed -i.bak \
            -e 's|lib/amd64|lib/aarch64|g' \
            -e 's|arg2="x86_64"|arg2="aarch64"|g' \
            platform_build/linux_ant/build.xml
        ;;
    linux-arm32)
        sed -i.bak 's|lib/i386|lib/arm|g' platform_build/linux_ant/build.xml
        ;;
    freebsd-x64)
        sed -i.bak \
            -e 's|-L/usr/X11R6/lib ||g' \
            -e 's|-Wl,-static,-lXxf86vm,-call_shared|-lXxf86vm|g' \
            platform_build/bsd_ant/build.xml
        ;;
    freebsd-arm64)
        sed -i.bak \
            -e 's|-L/usr/X11R6/lib ||g' \
            -e 's|-Wl,-static,-lXxf86vm,-call_shared|-lXxf86vm|g' \
            -e 's|lib/amd64|lib/aarch64|g' \
            platform_build/bsd_ant/build.xml
        ;;
esac

ant "$ANT_BIT_FLAG" jars compile_native

STAGE="$WORK/jar-stage"
rm -rf "$STAGE"
mkdir -p "$STAGE"

BUILT_SO="$(find libs bin -name 'liblwjgl*.so' 2>/dev/null | head -n 1)"
[ -n "$BUILT_SO" ] || { printf 'error: liblwjgl*.so not found after ant build\n' >&2; exit 1; }
# Stock Mojang LWJGL 2.9.4 looks for `liblwjgl.so` (without the `64` suffix) on
# aarch64/arm64, while patched builds and x86_64 look for `liblwjgl64.so`.
# Shipping both names on 64-bit targets avoids UnsatisfiedLinkError either way.
cp "$BUILT_SO" "$STAGE/$LWJGL_SO"
if [ "$LWJGL_SO" = "liblwjgl64.so" ]; then
    cp "$BUILT_SO" "$STAGE/liblwjgl.so"
fi

FOUND_OPENAL=""
for candidate in $OPENAL_CANDIDATES; do
    if [ -f "$candidate" ]; then
        FOUND_OPENAL="$candidate"
        break
    fi
done
[ -n "$FOUND_OPENAL" ] || { printf 'error: system libopenal.so not found\n' >&2; exit 1; }
cp -L "$FOUND_OPENAL" "$STAGE/$OPENAL_SO"
if [ "$OPENAL_SO" = "libopenal64.so" ]; then
    cp -L "$FOUND_OPENAL" "$STAGE/libopenal.so"
fi

DEST_DIR="$OUT_MAVEN/org/lwjgl/lwjgl/lwjgl-platform/${LWJGL2_VERSION}"
mkdir -p "$DEST_DIR"
JAR_PATH="$DEST_DIR/lwjgl-platform-${LWJGL2_VERSION}-${CLASSIFIER}.jar"
(cd "$STAGE" && jar cf "$JAR_PATH" ./*.so)

printf '==> Built %s\n' "$JAR_PATH"
