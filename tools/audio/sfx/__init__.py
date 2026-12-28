"""Sound effects and ambience. Each sound is a small function; `@sound` says how the game uses it."""

from __future__ import annotations

import json
import time

import numpy as np

from lib.core import CACHE, REPO, SR, add, db, fade, highpass, level, loudness, n, save_ogg, seeded, to_db, true_peak

SOUNDS: dict[str, dict] = {}
BEDS: dict[str, dict] = {}
MODULES = ("word", "diskos", "foley", "beasts", "places", "ui", "beds", "people")
DEFAULTS = {"bus": "SFX", "db": 0.0, "pitch": 0.05, "reach": 45.0, "size": 6.0, "loop": False, "caption": ""}


def sound(id, variants=1, peak=-3.0, quality=0.5, tail=0.02, **game):
    """Register a sound. `game` is what differs from DEFAULTS and goes to data/audio/sfx.json."""

    def wrap(f):
        SOUNDS[id] = dict(make=f, variants=variants, peak=peak, quality=quality, tail=tail, game=game)
        return f

    return wrap


def bed(id, seconds, lufs=-30.0):
    def wrap(f):
        BEDS[id] = dict(make=f, seconds=seconds, lufs=lufs)
        return f

    return wrap


def trim(x, floor_db=-62.0):
    """Remove silence at the end, and all but a hair of it at the front, so that sounds start when asked."""
    m = np.abs(x) if x.ndim == 1 else np.abs(x).max(axis=1)
    top = m.max()
    if top <= 0:
        return x
    live = np.nonzero(m > top * db(floor_db))[0]
    first = np.nonzero(m > top * db(-40))[0][0]
    return x[max(0, first - n(0.002)) : live[-1] + 1]


def _render(id):
    s = SOUNDS[id]
    looping = s["game"].get("loop", False)
    out = []
    for i in range(s["variants"]):
        x = np.asarray(s["make"](i, seeded("sfx", id, i)), np.float32)
        if not looping:
            x = fade(trim(x), 0.001, min(s["tail"], len(x) / SR / 3))
        x = x - x.mean(axis=0) if len(x) > n(0.2) else x
        out.append(x)
    # One gain for all variants keeps the differences between them.
    g = db(s["peak"] - to_db(max(np.abs(x).max() for x in out)))
    folder = REPO / "assets" / "audio" / "sfx"
    for old in folder.glob(f"{id}_[0-9]*.ogg"):
        if old.stem.rsplit("_", 1)[0] == id:
            old.unlink()
    for i, x in enumerate(out):
        save_ogg(folder / f"{id}_{i + 1}.ogg", x * g, s["quality"])
    return out


def build(kind, names):
    import importlib

    for m in MODULES:
        importlib.import_module(f"sfx.{m}")  # registers its sounds

    if kind == "ambience":
        for id, b in BEDS.items():
            if names and id not in names:
                continue
            t = time.time()
            x = level(np.asarray(b["make"](b["seconds"], seeded("bed", id)), np.float32), lufs=b["lufs"], ceiling_db=-3)
            save_ogg(REPO / "assets" / "audio" / "ambience" / f"{id}.ogg", x, 0.35)
            print(f"{id:18s} {len(x) / SR:6.1f} s  {loudness(x):6.1f} LUFS  {time.time() - t:.0f} s", flush=True)
        return
    broken = []
    for id in SOUNDS:
        if names and id not in names and not any(k.endswith("*") and id.startswith(k[:-1]) for k in names):
            continue
        try:
            out = _render(id)
        except Exception as e:  # one broken sound must not hold up the others
            import traceback

            broken.append(id)
            where = traceback.extract_tb(e.__traceback__)[-1]
            print(f"{id:24s} FAILED {type(e).__name__}: {e} ({where.filename.rsplit('/', 1)[-1]}:{where.lineno})", flush=True)
            continue
        print(f"{id:24s} x{len(out)}  {min(len(x) for x in out) / SR:5.2f}-{max(len(x) for x in out) / SR:5.2f} s", flush=True)
    data = {k: {a: b for a, b in s["game"].items() if DEFAULTS.get(a) != b} for k, s in sorted(SOUNDS.items())}
    path = REPO / "data" / "audio" / "sfx.json"
    path.write_text(json.dumps({k: v for k, v in data.items() if v}, indent=1) + "\n")
    if broken:
        raise SystemExit(f"failed: {' '.join(broken)}")
