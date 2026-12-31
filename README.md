# Conic LWJGL Natives

Automated build pipeline for Minecraft native libraries that are **not** published by upstream
Mojang or Maven Central:

| Library | Targets | Distribution |
| --- | --- | --- |
| **LWJGL 2** (`2.9.4-nightly-20150209`) | `linux-arm64`, `linux-arm32`, `freebsd-x64`, `freebsd-arm64` | Maven repository layout on Conic R2 (`https://maven.conicmc.app/`) and/or Maven Central |
| **LWJGL 3** (`3.3.3`) | `freebsd-arm64` | Maven repository layout on Conic R2 (`https://maven.conicmc.app/`) and/or Maven Central |

> Artifacts are **never** served from GitHub Releases so users in mainland China can download them
> reliably. Every published JAR ships with `.sha1`, `.sha256`, `.pom`, and an aggregated
> `natives-index.json` consumed by `api.conicmc.app/meta/v1/natives` (`NATIVES_UPSTREAM_URL`).

## Scripts

- `scripts/build-lwjgl2.sh <target>` — Builds `liblwjgl*.so` and `libopenal*.so` from source for
  `linux-arm64`, `linux-arm32`, `freebsd-x64`, or `freebsd-arm64`, and packages
  `lwjgl-platform-2.9.4-nightly-20150209-natives-<target>.jar`.
- `scripts/build-lwjgl3-freebsd-arm64.sh` — Builds LWJGL 3.3.3 native `.so` modules on FreeBSD
  `arm64` and packages Maven-layout `lwjgl-*-3.3.3-natives-freebsd-arm64.jar` files with the
  standard `freebsd/arm64/org/lwjgl/...` internal layout expected by LWJGL's `SharedLibraryLoader`.
- `scripts/generate-index.py <maven-dir> <repo-base-url> <out-json>` — Computes SHA-1 / byte sizes
  for every produced JAR and emits `natives-index.json` matching `api-server`'s `NativesManifest`
  schema.

## Publishing

CI uploads the generated `maven/` tree and `natives-index.json` directly to Cloudflare R2
(`R2_BUCKET`, `R2_ENDPOINT`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, fronted by
`https://maven.conicmc.app/`) and optionally publishes signed Maven Central bundles when
`MAVEN_CENTRAL_TOKEN` is configured.
