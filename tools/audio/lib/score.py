"""Cues, stems and tracks: a tiny notation, humanised playback, rooms, and seamless loops.

Time: one bar is 3.6 s, exactly one figure of the Master-Word, everywhere in the game. A cue can
therefore change to any other cue, and the player's own beats can fall on the music, at any bar.
"""

from __future__ import annotations

import json
import math
import re
from pathlib import Path

import numpy as np

from . import space
from .core import CACHE, REPO, SR, add, db, fit, limit, loudness, lowpass, n, pan, save_ogg, save_wav, seeded, shelf, stereo, to_db, true_peak
from .sampler import hit, midi, voice

BEAT = 0.9
BAR = 3.6
PRE = 0.4  # seconds kept before the first beat: players begin a note early so that it sounds on time
WORD = ((0.0, 1.0), (0.9, 0.9), (1.35, 0.45), (1.8, 1.0))  # seconds, weight: DOOM . . DOOM da DOOM


def parse(text: str, transpose: float = 0.0):
    """'D4:1 F4:.5 r:1 [D4 A4]:2 G4:1! E4:1?'  ->  [(beat, beats, [midi], accent)].

    `!` leans on a note, `?` lets it fall away. A trailing `/v` sets a vowel (choir).
    """
    out, at = [], 0.0
    for tok in re.findall(r"\[[^\]]*\]:\S+|\S+", text):
        if tok == "|":
            continue
        head, rest = tok.rsplit(":", 1)
        vowel = None
        if "/" in rest:
            rest, vowel = rest.split("/")
        acc = rest.count("!") - rest.count("?")
        beats = float(rest.strip("!?"))
        names = head.strip("[]").split()
        if names != ["r"]:
            out.append((at, beats, [midi(x) + transpose for x in names], acc, vowel))
        at += beats
    return out, at


class Track:
    """One player or section in a cue."""

    def __init__(self, cue, stem, inst, pan=0.0, gain=0.0, send=None, eq=None, loose=1.0, dark=0.0, delay=0.0):
        self.cue, self.stem, self.inst = cue, stem, inst
        self.pan, self.gain, self.send, self.eq = pan, gain, send or {}, eq
        self.loose, self.dark, self.delay = loose, dark, delay
        self.events, self.raw, self.auto, self.spans = [], [], [], []

    # -- writing --

    def play(self, text, bar=0.0, vel=0.5, legato=True, transpose=0.0, release=None, attack=0.0, hold=1.0, times=1, dyn=None):
        """Lay down a line at a bar. dyn = [(beat in this line, level 0..1), ...]."""
        for r in range(times):
            notes, length = parse(text, transpose)
            t0 = bar * 4 + r * length
            self.spans.append((t0, length))
            for i, (at, beats, ps, acc, _) in enumerate(notes):
                prev = notes[i - 1] if i else None
                joined = legato and prev is not None and abs(prev[0] + prev[1] - at) < 1e-6 and len(ps) == 1 and prev[2] != ps
                nxt = legato and i + 1 < len(notes) and abs(notes[i + 1][0] - at - beats) < 1e-6
                self.events.append(dict(at=t0 + at, beats=beats * hold, ps=ps, vel=min(1.0, vel * (1 + 0.16 * acc)), joined=joined,
                                        tied=nxt, release=release, attack=attack))
            if dyn:
                self.auto += [(t0 + b, v) for b, v in dyn]
        return self

    def swell(self, *points):
        """Dynamics over the whole cue: (bar, level 0..1) pairs. Loud is also brighter."""
        self.auto += [(b * 4, v) for b, v in points]
        return self

    def audio(self, x, bar=0.0, gain=0.0, offset=0.0):
        """Place ready-made audio (choir, drones, percussion)."""
        self.raw.append((n(bar * BAR + offset), stereo(x), db(gain)))
        return self

    def word(self, kinds, bar, bars=1, every=1, vel=0.6, light=None, pick=0, gain=0.0, weights=None, skip=()):
        """Beat the Master-Word. kinds = (heavy sample, light sample) as (name, contains) pairs."""
        rng = seeded("word", self.cue.id, self.stem, bar)
        heavy, soft = kinds
        for b in range(0, bars, every):
            for i, (t, w) in enumerate(WORD):
                if i in skip:
                    continue
                name, has = soft if i == 2 else heavy
                w = (weights or [1, 0.9, 0.5, 1])[i]
                x = hit(name, pick + b * 3 + i, has)
                self.raw.append((n((bar + b) * BAR + t + rng.normal(0, 0.004)), x, db(-24 * (1 - vel * w) + gain)))
        return self

    # -- sounding --

    def render(self, length: int) -> np.ndarray:
        """The track, beginning PRE seconds before bar 0."""
        buf = np.zeros((length, 2), np.float32)
        for at, x, g in self.raw:
            add(buf, x, at + n(PRE), g)
        if self.events:
            v = voice(self.inst)
            rng = seeded("perform", self.cue.id, self.stem, self.inst)
            for i, e in enumerate(self.events):
                t = PRE + e["at"] * BEAT + self.delay + float(np.clip(rng.normal(0, 0.011), -0.03, 0.03)) * self.loose
                dur = e["beats"] * BEAT
                many = len(e["ps"]) > 1
                order = rng.permutation(len(e["ps"])) if v.kind == "s" else np.arange(len(e["ps"]))
                for k, p in enumerate(e["ps"]):
                    vel = float(np.clip(e["vel"] * (1 + rng.normal(0, 0.05) * self.loose), 0.02, 1))
                    rel = e["release"] if e["release"] is not None else (0.09 if e["tied"] else 0.45)
                    if v.kind == "p" and e["release"] is None:
                        rel = 9.0
                    skip = 0.05 if e["joined"] and v.kind == "s" else 0.0
                    att = 0.07 if skip else e["attack"]
                    x, lead = v.note(p, dur + (0.05 if e["tied"] else 0), vel, att, rel, skip,
                                     cents=float(rng.normal(0, 2.5)), seed=f"{self.cue.id}{self.stem}{i}")
                    spread = order[k] * 0.014 if many else 0.0
                    # Louder is also brighter: velocity opens a gentle low-pass.
                    cut = 1800 * 2 ** (3.6 * vel) * (1 - 0.6 * self.dark)
                    if cut < 15000:
                        x = lowpass(x, cut, 1)
                    add(buf, x, n(t - lead - (0.03 if skip else 0) + spread), db(-26 * (1 - vel)))
        if self.auto:
            pts = sorted(self.auto)
            env = np.interp((np.arange(length) / SR - PRE) / BEAT, [p[0] for p in pts], [p[1] for p in pts]).astype(np.float32)
            dull = lowpass(buf, 1400, 1)
            buf = dull + (buf - dull) * env[:, None]
            buf *= (10 ** ((-24 * (1 - env)) / 20)).astype(np.float32)[:, None] * (env > 0.001)[:, None]
        if self.eq:
            buf = self.eq(buf)
        return pan(buf, self.pan) * db(self.gain)


class Cue:
    """A piece of music: named stems of identical length."""

    def __init__(self, id, bars, loop=True, tail=9.0, lufs=-18.0, notes=""):
        self.id, self.bars, self.loop, self.lufs, self.notes = id, bars, loop, lufs, notes
        self.length = n(bars * BAR)
        self.tail = n(tail)
        self.tracks, self.stems, self.layers, self.balance = [], {}, {}, {}

    def track(self, stem, inst, **kw) -> Track:
        t = Track(self, stem, inst, **kw)
        self.tracks.append(t)
        return t

    def layer(self, stem, gain=0.0, **meta):
        """Order and trim of a stem, and when the game hears it: fully in at intensity `from`,
        fully there up to `until`, each with a quarter of the scale to come and go."""
        self.layers[stem] = dict(gain=gain, **meta)
        return self

    def render(self, only=None):
        total = n(PRE) + self.length + self.tail
        names = list(self.layers) or sorted({t.stem for t in self.tracks})
        for stem in names:
            if only and stem not in only:
                continue
            dry = np.zeros((total, 2), np.float32)
            buses = {}
            for t in self.tracks:
                if t.stem != stem:
                    continue
                x = t.render(total)
                live = x[np.abs(x).max(axis=1) > 1e-4]
                if len(live):
                    self.balance.setdefault(stem, {}).setdefault(t.inst, []).append(float(np.square(live).mean()))
                dry += x
                for room, g in t.send.items():
                    buses.setdefault(room, np.zeros((total, 2), np.float32))
                    add(buses[room], x, 0, db(g))
            for room, x in buses.items():
                wet = space.reverb(x, room, tail=True)
                if len(wet) > len(dry):
                    dry = fit(dry, len(wet))
                add(dry, wet, 0)
            self.stems[stem] = self._close(dry) * db(self.layers.get(stem, {}).get("gain", 0.0))
        return self

    def _close(self, x):
        """Fold everything that rings past the end back over the start, as if it had always looped."""
        early, x = x[: n(PRE)], x[n(PRE) :]
        if not self.loop:
            x = x[: self.length + self.tail].copy()
            k = min(n(4.0), self.tail)
            x[-k:] *= (np.cos(np.linspace(0, math.pi / 2, k)) ** 2).astype(np.float32)[:, None]
            x[: n(0.004)] *= np.linspace(0, 1, n(0.004)).astype(np.float32)[:, None]
            return x
        out = x[: self.length].copy()
        for i in range(1, len(x) // self.length + 1):
            part = x[i * self.length : (i + 1) * self.length]
            out[: len(part)] += part
        out[-len(early) :] += early  # what sounds before the first beat belongs at the end of the loop
        return out

    def mix(self, weights=None) -> np.ndarray:
        return sum(s * (1.0 if weights is None else weights.get(k, 0.0)) for k, s in self.stems.items())

    def finish(self, out: Path | None = None, quality=0.4, preview=True) -> dict:
        """Set the level once for all stems together, write them, and return the game's data."""
        out = out or REPO / "assets" / "audio" / "music"
        # Each stem has its own place in the mix (`at`, LUFS): the quietest must hold a scene by itself.
        for k, m in self.layers.items():
            if "at" in m and k in self.stems:
                x = self.stems[k]
                self.stems[k] = limit(x * db(m["at"] - loudness(x)), -1.5)
        ref = self.mix({k: v.get("ref", 1.0) for k, v in self.layers.items()} if self.layers else None)
        g = 1.0 if any("at" in m for m in self.layers.values()) else db(self.lufs - loudness(ref))
        full = self.mix() * g
        pk = true_peak(full)
        if pk > -1.0 and g != 1.0:
            # Leave the balance alone: hold each stem's peaks instead of turning the cue down.
            self.stems = {k: limit(s * g, -1.0 - 20 * math.log10(max(1, len(self.stems))) * 0.45) for k, s in self.stems.items()}
        else:
            self.stems = {k: s * g for k, s in self.stems.items()}
        rows = []
        for k, s in self.stems.items():
            save_ogg(out / f"{self.id}_{k}.ogg", s, quality)
            meta = self.layers.get(k, {})
            row = {"id": k, "file": f"{self.id}_{k}.ogg"}
            if meta.get("from", 0) > 0:
                row["fade_in"] = [round(max(0.0, meta["from"] - 0.25), 2), meta["from"]]
            if "until" in meta:
                row["fade_out"] = [meta["until"], round(min(1.0, meta["until"] + 0.25), 2)]
            if meta.get("positional"):
                row["positional"] = True
            rows.append(row)
        if preview:
            save_wav(CACHE / "mix" / f"{self.id}.wav", limit(self.mix({k: v.get("ref", 1.0) for k, v in self.layers.items()} if self.layers else None), -1))
        full = self.mix()
        print(f"{self.id}: {self.bars} bars, {len(self.stems)} stems, mix {loudness(full):.1f} LUFS, peak {true_peak(full):.1f} dBTP; " +
              ", ".join(f"{k} {loudness(s):.1f}" for k, s in self.stems.items()))
        for k, b in self.balance.items():
            print(f"    {k}: " + "  ".join(f"{i} {10 * math.log10(max(v) + 1e-12):.0f}" for i, v in b.items()))
        return {"id": self.id, "loop": self.loop, "bars": self.bars, "notes": self.notes, "layers": rows}
