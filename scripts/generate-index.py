#!/usr/bin/env python3
# Conic LWJGL Natives
# Copyright 2022-2026 ConicMC developers. All rights reserved.
# SPDX-License-Identifier: GPL-3.0-only

"""Generate .sha1/.sha256 sidecars and natives-index.json from a Maven tree."""

import datetime
import hashlib
import json
import pathlib
import sys


def digests(path: pathlib.Path) -> tuple[str, str, int]:
    data = path.read_bytes()
    return (
        hashlib.sha1(data).hexdigest(),
        hashlib.sha256(data).hexdigest(),
        len(data),
    )


def main() -> None:
    if len(sys.argv) != 4:
        sys.exit("usage: generate-index.py <maven-dir> <repo-base-url> <out-json>")

    maven_dir = pathlib.Path(sys.argv[1]).resolve()
    base_url = sys.argv[2].rstrip("/") + "/"
    out_json = pathlib.Path(sys.argv[3]).resolve()

    platforms: dict[str, dict] = {}

    for jar in sorted(maven_dir.rglob("*.jar")):
        rel = jar.relative_to(maven_dir).as_posix()
        sha1, sha256, size = digests(jar)
        jar.with_suffix(".jar.sha1").write_text(sha1 + "\n")
        jar.with_suffix(".jar.sha256").write_text(sha256 + "\n")
        url = base_url + rel

        parts = rel.split("/")
        if len(parts) < 4:
            continue
        filename = parts[-1]
        version = parts[-2]
        artifact = parts[-3]
        group = ".".join(parts[:-3])
        prefix = f"{artifact}-{version}-"
        if not filename.startswith(prefix) or not filename.endswith(".jar"):
            continue
        classifier = filename[len(prefix) : -len(".jar")]

        platform_map = {
            "natives-linux-arm64": "linux-arm64",
            "natives-linux-arm32": "linux-arm32",
            "natives-freebsd": "freebsd-x64",
            "natives-freebsd-arm64": "freebsd-arm64",
        }
        platform_key = platform_map.get(classifier)
        if not platform_key:
            continue

        entry = platforms.setdefault(platform_key, {})
        if group == "org.lwjgl":
            lwjgl3 = entry.setdefault(
                "lwjgl3",
                {
                    "classifier": classifier,
                    "minSupportedVersion": version,
                    "upgradeVersion": version,
                    "commonMavenBaseUrl": "https://repo1.maven.org/maven2/",
                    "nativeMavenBaseUrl": base_url,
                    "artifacts": {},
                },
            )
            coord = f"{group}:{artifact}:{version}:{classifier}"
            lwjgl3["artifacts"][coord] = {
                "url": url,
                "sha1": sha1,
                "size": size,
            }
        elif group == "org.lwjgl.lwjgl" and artifact == "lwjgl-platform":
            entry["lwjgl2"] = {
                "natives": [
                    {
                        "name": f"{group}:{artifact}:{version}:{classifier}",
                        "url": url,
                        "path": rel,
                        "sha1": sha1,
                        "size": size,
                        "extract": True,
                    }
                ],
                "common": [],
            }

    manifest = {
        "schemaVersion": 1,
        "updatedAt": datetime.datetime.now(datetime.timezone.utc)
        .replace(microsecond=0)
        .isoformat()
        .replace("+00:00", "Z"),
        "platforms": platforms,
    }
    out_json.parent.mkdir(parents=True, exist_ok=True)
    out_json.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    print(f"wrote {out_json} ({len(platforms)} platforms)")


if __name__ == "__main__":
    main()
