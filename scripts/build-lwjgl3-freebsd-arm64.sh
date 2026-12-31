#!/bin/sh
# Conic LWJGL Natives
# Copyright 2022-2026 ConicMC developers. All rights reserved.
# SPDX-License-Identifier: GPL-3.0-only
#
# Builds LWJGL 3 native libraries on FreeBSD arm64 (`aarch64`) and packages
# Maven-layout JARs (`org/lwjgl/<module>/<ver>/<module>-<ver>-natives-freebsd-arm64.jar`)
# with the `freebsd/arm64/org/lwjgl/...` directory layout expected by LWJGL 3's
# SharedLibraryLoader.

set -eu

LWJGL3_VERSION="${LWJGL3_VERSION:-3.3.3}"
OUT_MAVEN="${1:-$(pwd)/dist/maven}"
WORK="$(pwd)/build/lwjgl3-freebsd-arm64"
MODULES="lwjgl lwjgl-glfw lwjgl-jemalloc lwjgl-openal lwjgl-opengl lwjgl-stb lwjgl-tinyfd lwjgl-freetype"

[ "$(uname -s)" = "FreeBSD" ] || {
    printf 'error: build-lwjgl3-freebsd-arm64.sh must run on FreeBSD\n' >&2
    exit 1
}

mkdir -p "$WORK" "$OUT_MAVEN"
OUT_MAVEN="$(cd "$OUT_MAVEN" && pwd)"
if [ ! -d "$WORK/src" ]; then
    git clone --depth 1 --branch "$LWJGL3_VERSION" https://github.com/LWJGL/lwjgl3.git "$WORK/src"
fi

cd "$WORK/src"
ant -Dplatform=freebsd -Dbuild.arch=arm64 -Dbuild.offline=false compile-templates compile compile-native

LIB_ROOT="$WORK/src/bin/libs/native/freebsd/arm64/org/lwjgl"
[ -d "$LIB_ROOT" ] || {
    printf 'error: native output directory %s not found\n' "$LIB_ROOT" >&2
    exit 1
}

for module in $MODULES; do
    SUB="${module#lwjgl-}"
    STAGE="$WORK/stage-$module"
    rm -rf "$STAGE"
    if [ "$module" = "lwjgl" ]; then
        mkdir -p "$STAGE/freebsd/arm64/org/lwjgl"
        cp "$LIB_ROOT"/liblwjgl.so "$STAGE/freebsd/arm64/org/lwjgl/"
    else
        [ -d "$LIB_ROOT/$SUB" ] || {
            printf 'warning: skipping absent module %s\n' "$module" >&2
            continue
        }
        mkdir -p "$STAGE/freebsd/arm64/org/lwjgl/$SUB"
        cp "$LIB_ROOT/$SUB"/*.so "$STAGE/freebsd/arm64/org/lwjgl/$SUB/"
    fi

    DEST_DIR="$OUT_MAVEN/org/lwjgl/${module}/${LWJGL3_VERSION}"
    mkdir -p "$DEST_DIR"
    JAR_PATH="$DEST_DIR/${module}-${LWJGL3_VERSION}-natives-freebsd-arm64.jar"
    (cd "$STAGE" && jar cf "$JAR_PATH" freebsd)
    printf '==> Built %s\n' "$JAR_PATH"
done
