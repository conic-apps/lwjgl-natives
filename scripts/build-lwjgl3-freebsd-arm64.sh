#!/bin/sh
# Conic LWJGL Natives
# Copyright 2022-2026 ConicMC developers. All rights reserved.
# SPDX-License-Identifier: GPL-3.0-only
#
# Builds LWJGL 3 native libraries on FreeBSD arm64 (`aarch64`) and packages
# Maven-layout JARs (`org/lwjgl/<module>/<ver>/<module>-<ver>-natives-freebsd-arm64.jar`)
# with the `freebsd/arm64/org/lwjgl/...` + `META-INF/.../*.sha1` layout expected
# by LWJGL 3's SharedLibraryLoader.

set -eu

LWJGL3_VERSION="${LWJGL3_VERSION:-3.3.6}"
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

# Build standalone libjemalloc.so with `je_` prefix (matching LWJGL's jemalloc binding).
JEMALLOC_SO="$WORK/libjemalloc.so"
if [ ! -f "$JEMALLOC_SO" ]; then
    if [ ! -d "$WORK/jemalloc" ]; then
        git clone --depth 1 --branch 5.3.0 https://github.com/jemalloc/jemalloc.git "$WORK/jemalloc"
    fi
    (
        cd "$WORK/jemalloc"
        autoconf
        ./configure --with-jemalloc-prefix=je_ --disable-stats --disable-prof --disable-doc
        gmake -j"$(sysctl -n hw.ncpu)" build_lib_shared
        cp lib/libjemalloc.so.2 "$JEMALLOC_SO"
        strip "$JEMALLOC_SO"
    )
fi

cd "$WORK/src"

# Enable only the bindings Minecraft requires; disable all others so compile-native
# finishes quickly and needs no extra third-party C/C++ libraries.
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

# Step 1: download build-time Java/Kotlin dependencies and generate C sources.
# shellcheck disable=SC2086
ant -Dplatform=freebsd -Dbuild.arch=arm64 -Dbuild.offline=false $BINDING_FLAGS \
    compile-templates compile

# Step 2: supply FreeBSD's libffi.a (upstream LWJGL does not publish freebsd/arm64 prebuilts)
# and mark external native dependencies satisfied so `compile-native` runs offline.
LIB_BASE="$WORK/src/bin/libs/native/freebsd/arm64"
LIB_ROOT="$LIB_BASE/org/lwjgl"
mkdir -p "$LIB_ROOT"
if [ -f /usr/local/lib/libffi.a ]; then
    cp /usr/local/lib/libffi.a "$LIB_ROOT/libffi.a"
else
    printf 'error: /usr/local/lib/libffi.a not found (install pkg libffi)\n' >&2
    exit 1
fi
touch "$LIB_BASE/touch.txt"

# Step 3: compile core + opengl + stb + tinyfd native shared libraries.
# shellcheck disable=SC2086
ant -Dplatform=freebsd -Dbuild.arch=arm64 -Dbuild.offline=true $BINDING_FLAGS \
    compile-native

# Step 4: stage system / freshly-built third-party shared libraries expected by LWJGL.
mkdir -p "$LIB_ROOT/glfw" "$LIB_ROOT/openal" "$LIB_ROOT/freetype" "$LIB_ROOT/jemalloc"
cp -L /usr/local/lib/libglfw.so "$LIB_ROOT/glfw/libglfw.so"
cp -L /usr/local/lib/libopenal.so "$LIB_ROOT/openal/libopenal.so"
cp -L /usr/local/lib/libfreetype.so "$LIB_ROOT/freetype/libfreetype.so"
cp -L "$JEMALLOC_SO" "$LIB_ROOT/jemalloc/libjemalloc.so"

for module in $MODULES; do
    SUB="${module#lwjgl-}"
    STAGE="$WORK/stage-$module"
    rm -rf "$STAGE"
    if [ "$module" = "lwjgl" ]; then
        REL_DIR="freebsd/arm64/org/lwjgl"
        mkdir -p "$STAGE/$REL_DIR" "$STAGE/META-INF/$REL_DIR"
        cp "$LIB_ROOT/liblwjgl.so" "$STAGE/$REL_DIR/liblwjgl.so"
        sha1 -q "$STAGE/$REL_DIR/liblwjgl.so" > "$STAGE/META-INF/$REL_DIR/liblwjgl.so.sha1"
    else
        [ -d "$LIB_ROOT/$SUB" ] || {
            printf 'warning: skipping absent module %s\n' "$module" >&2
            continue
        }
        REL_DIR="freebsd/arm64/org/lwjgl/$SUB"
        mkdir -p "$STAGE/$REL_DIR" "$STAGE/META-INF/$REL_DIR"
        for so in "$LIB_ROOT/$SUB"/*.so; do
            [ -f "$so" ] || continue
            base="$(basename "$so")"
            cp "$so" "$STAGE/$REL_DIR/$base"
            sha1 -q "$STAGE/$REL_DIR/$base" > "$STAGE/META-INF/$REL_DIR/$base.sha1"
        done
    fi

    DEST_DIR="$OUT_MAVEN/org/lwjgl/${module}/${LWJGL3_VERSION}"
    mkdir -p "$DEST_DIR"
    JAR_PATH="$DEST_DIR/${module}-${LWJGL3_VERSION}-natives-freebsd-arm64.jar"
    (cd "$STAGE" && jar cf "$JAR_PATH" freebsd META-INF)
    printf '==> Built %s\n' "$JAR_PATH"
done
