#!/usr/bin/env python3
"""Download the CC0 source material listed in sources.json into a cache folder.

Usage: fetch_sources.py CACHE_DIR [--res 1k]

The cache belongs outside the repository. Files are checked against the MD5
sums that the Poly Haven API publishes, and are skipped when already present.
"""
import argparse
import hashlib
import json
import pathlib
import subprocess

API = "https://api.polyhaven.com/files/"
AGENT = "noctivaga-asset-fetch"
MAPS = {"Diffuse": "diff", "nor_gl": "nor", "Rough": "rough", "Displacement": "disp", "AO": "ao"}


def curl(url: str, target: pathlib.Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["curl", "-fsSL", "--retry", "4", "-m", "300", "-A", AGENT, "-o", str(target), url], check=True
    )


def fetch(entry: dict, target: pathlib.Path) -> None:
    if target.exists() and hashlib.md5(target.read_bytes()).hexdigest() == entry["md5"]:
        return
    curl(entry["url"], target)
    if hashlib.md5(target.read_bytes()).hexdigest() != entry["md5"]:
        raise SystemExit(f"checksum mismatch: {target.name}")
    print("fetched", target.name)


def listing(asset: str, cache: pathlib.Path) -> dict:
    index = cache / "index" / f"{asset}.json"
    if not index.exists():
        curl(API + asset, index)
    return json.loads(index.read_text())


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=pathlib.Path)
    parser.add_argument("--res", default="1k")
    args = parser.parse_args()
    sources = json.loads((pathlib.Path(__file__).parent / "sources.json").read_text())
    for name in sources["textures"]:
        files = listing(name, args.cache)
        for key, short in MAPS.items():
            variants = files.get(key, {}).get(args.res)
            if not variants:
                print("no", key, "for", name)
                continue
            kind = "png" if "png" in variants else "jpg"
            fetch(variants[kind], args.cache / "textures" / name / f"{short}.{kind}")
    for name in sources["models"]:
        entry = listing(name, args.cache)["gltf"][args.res]["gltf"]
        folder = args.cache / "models" / name
        fetch(entry, folder / f"{name}.gltf")
        for relative, include in entry.get("include", {}).items():
            path = (folder / relative).resolve()
            if folder.resolve() not in path.parents:
                raise SystemExit(f"refusing path outside the cache: {relative}")
            fetch(include, path)


if __name__ == "__main__":
    main()
