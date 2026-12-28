"""A small orchestral sampler over the CC0 VSCO 2 CE recordings.

Samples are indexed once (true pitch, onset, steady region, level) because file names are not
consistent about octaves or tuning, and nobody on this project can hear a wrong note.
"""

from __future__ import annotations

import json
import math
import os
import re
from collections import defaultdict
from functools import lru_cache
from pathlib import Path

import numpy as np
from numba import njit

from .core import CACHE, SR, db, follow, highpass, load, lowpass, n, seeded, stereo, to_db

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
VSCO = Path(os.environ.get("NOCT_VSCO", "sources/vsco"))

# instrument: (folder, file pattern, kind)   kind: s = sustained, p = plucked or struck
INSTRUMENTS = {
    "violins": ("Strings/Violin Section/susVib", r"susVib_([A-G]#?)(\d)_v(\d)", "s"),
    "violins_trem": ("Strings/Violin Section/Trem", r"Trem_([A-G]#?)(\d)_v(\d)", "s"),
    "violins_pizz": ("Strings/Violin Section/Pizz", r"Pizz_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "violins_spic": ("Strings/Violin Section/Spic", r"Spic_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "violas": ("Strings/Viola Section/susvib", r"susvib_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "violas_trem": ("Strings/Viola Section/trem", r"trem_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "violas_spic": ("Strings/Viola Section/spic", r"spic_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "violas_pizz": ("Strings/Viola Section/pizz", r"pizz_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "cellos": ("Strings/Cello Section/susvib", r"susvib_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "cellos_trem": ("Strings/Cello Section/trem", r"trem_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "cellos_spic": ("Strings/Cello Section/spic", r"spic_([A-G]#?)(\d)_v(\d)_RR(\d)", "p"),
    "cellos_pizz": ("Strings/Cello Section/pizzT", r"pizzT_([A-G]#?)(\d)_v(\d)_RR(\d)", "p"),
    "bass": ("Strings/Solo Contrabass/SusVib", r"SusVib_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "bass_nv": ("Strings/Solo Contrabass/SusNV", r"SusNV_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "bass_trem": ("Strings/Solo Contrabass/Trem", r"Trem_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "bass_pizz": ("Strings/Solo Contrabass/Pizz", r"Pizz_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "bass_spic": ("Strings/Solo Contrabass/Spic", r"Spic_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "violin": ("Strings/Solo Violin/Arco Vib", r"ArcoVib_([A-G]#?)(\d)_(\w+)", "s"),
    "violin_trem": ("Strings/Solo Violin/Trem", r"trem_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "harp": ("Strings/Harp", r"KSHarp_([A-G]#?)(\d)_(\w+)", "p"),
    "flute": ("Woodwinds/Flute/susvib", r"susvib_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "flute_nv": ("Woodwinds/Flute/susNV", r"susNV_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "flute_exp": ("Woodwinds/Flute/expvib", r"expvib_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "clarinet": ("Woodwinds/Clarinet/susLong", r"susLong_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "oboe": ("Woodwinds/Oboe/Vib", r"Vib_([A-G]#?)(\d)_v(\d)", "s"),
    "oboe_nv": ("Woodwinds/Oboe/Sus", r"Sus_([A-G]#?)(\d)_v(\d)", "s"),
    "bassoon": ("Woodwinds/Bassoon/vib", r"Bassoon_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "bassoon_nv": ("Woodwinds/Bassoon/sus", r"Bassoon_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "horn": ("Brass/F Horn/sus", r"sus_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "horn_mute": ("Brass/F Horn/mute", r"mute_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "horn_stac": ("Brass/F Horn/stac", r"stac_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "trumpet": ("Brass/Trumpet/sus", r"sus_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "trumpet_vib": ("Brass/Trumpet/susvib", r"susvib_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "trumpet_far": ("Brass/Trumpet/harmonM-sus", r"harmonM-sus_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "trumpet_mute": ("Brass/Trumpet/straightM-sus", r"straightM-sus_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "trombone": ("Brass/Tenor Trombone/sus", r"sus_([A-G]#?)(\d)_v(\d)_(\d)", "s"),
    "trombone_stac": ("Brass/Tenor Trombone/stac", r"stac_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "tuba": ("Brass/Tuba/sus", r"sus_([A-G]#?)(\d)_v(\d)_rr(\d)", "s"),
    "tuba_stac": ("Brass/Tuba/stac", r"stac_([A-G]#?)(\d)_v(\d)_rr(\d)", "p"),
    "organ": ("Keys/Organ/Quiet", r"Man3Quiet_(\d+)", "s"),
    "organ_ped": ("Keys/Organ/Quiet", r"PedalQuiet_(\d+)", "s"),
    "organ_loud": ("Keys/Organ/Loud", r"Man3Open_(\d+)", "s"),
    "organ_loud_ped": ("Keys/Organ/Loud", r"Rode_Pedal_(\d+)", "s"),
    "glock": ("Percussion/Glock", r"glock_medium_([A-G]#?)(\d)", "p"),
    "marimba": ("Percussion/Marimba", r"Outrigger_([A-G]#?)(\d)_(\w+?)_", "p"),
}
DYNAMICS = {"ppp": 1, "pp": 1, "p": 1, "mp": 2, "mf": 2, "f": 3, "ff": 4, "fff": 5, "quiet": 1, "loud": 3}


def midi(note) -> float:
    if not isinstance(note, str):
        return float(note)
    m = re.fullmatch(r"([A-G])([#b]*)(-?\d)", note)
    if not m:
        raise ValueError(f"not a note: {note}")
    return NAMES[m[1]] + m[2].count("#") - m[2].count("b") + 12 * (int(m[3]) + 1)


def hz(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


# --- measuring ----------------------------------------------------------------


def _spectrum(x):
    """Whitened log spectrum with fine bins, so partials count by presence and not only by power."""
    size = 1 << 17
    w = np.hanning(len(x))
    s = np.abs(np.fft.rfft(x * w, size))
    return s, SR / size


def salience(s, step, f0, partials=10):
    """How well a spectrum is explained by a harmonic tone at f0 (penalises missing odd partials)."""
    total = 0.0
    for h in range(1, partials + 1):
        f = f0 * h
        if f > 9000:
            break
        a, b = int(f * 0.991 / step), int(f * 1.009 / step) + 2
        total += math.sqrt(float(s[a:b].max())) / h**0.35
    return total


def find_pitch(x, lo, hi, step_cents=8):
    s, step = _spectrum(x)
    s = s / (s.max() + 1e-12)
    grid = lo * 2 ** (np.arange(0, 1200 * math.log2(hi / lo), step_cents) / 1200)
    sc = np.array([salience(s, step, f) for f in grid])
    return grid, sc, s, step


def refine(s, step, f0, partials=6):
    """Sharpen f0 to about a cent from the measured positions of its strongest partials."""
    num = den = 0.0
    for h in range(1, partials + 1):
        f = f0 * h
        if f > 7000:
            break
        a, b = int(f * 0.975 / step), int(f * 1.025 / step) + 2
        k = a + int(np.argmax(s[a:b]))
        if 0 < k < len(s) - 1 and s[k] > 0.02:
            y0, y1, y2 = np.log(s[k - 1 : k + 2] + 1e-12)
            d = 0.5 * (y0 - y2) / (y0 - 2 * y1 + y2 + 1e-12)
            w = float(s[k]) ** 0.5
            num += w * (k + float(np.clip(d, -1, 1))) * step / h
            den += w
    return num / den if den else f0


def _measure(path: str, kind: str) -> dict:
    x = load(path)
    m = highpass(x.mean(axis=1) if x.ndim == 2 else x, 25)
    e = follow(m, 12)
    top = np.percentile(e, 98) if kind == "s" else e.max()
    on = int(np.argmax(e > top * 0.05))
    att = int(np.argmax(e[on:] > top * (0.6 if kind == "s" else 0.8)))
    if kind == "s":
        slow = follow(m, 120)
        body = np.median(slow[on + att : on + att + n(3)])
        alive = np.nonzero(slow > body * 0.5)[0]
        end = int(alive[-1]) if len(alive) else len(m)
        a = min(on + att + n(0.35), max(end - n(1.0), on))
        lev = float(np.sqrt(np.mean(m[a:end] ** 2)))
        seg = m[a : a + n(1.6)]
    else:
        end = len(m)
        lev = float(e.max())
        seg = m[on + att + n(0.03) : on + att + n(0.75)]
        if len(seg) < n(0.08):
            seg = m[on : on + n(0.3)]
    return {"on": on, "att": att, "end": end, "level": lev, "_seg": seg}


def build_index(root: Path = VSCO, out: Path | None = None) -> dict:
    out = out or CACHE / "samples.json"
    index = {}
    for inst, (folder, pat, kind) in INSTRUMENTS.items():
        rows = []
        for f in sorted((root / folder).glob("*.wav")):
            m = re.search(pat, f.name)
            if not m:
                continue
            g = m.groups()
            if inst.startswith("organ"):
                named, vel = None, 1
            else:
                named = NAMES[g[0][0]] + ("#" in g[0]) + 12 * (int(g[1]) + 1)
                v = g[2] if len(g) > 2 and g[2] else "1"
                vel = int(v) if v.isdigit() else DYNAMICS.get(v, 2)
            row = _measure(str(f), kind)
            seg = row.pop("_seg")
            s, step = _spectrum(seg)
            s = s / (s.max() + 1e-12)
            row.update(file=str(f.relative_to(root)), vel=vel)
            if named is not None:
                sc = {o: salience(s, step, hz(named + 12 * o)) for o in (-1, 0, 1, 2)}
                row.update(named=named, oct=sc)
            else:
                grid = np.arange(20, 108)
                ss = [salience(s, step, hz(k)) for k in grid]
                row.update(named=int(grid[int(np.argmax(ss))]), oct=None, order=int(g[-1]))
            row["_s"], row["_step"] = s, step
            rows.append(row)
        if not rows:
            raise SystemExit(f"no samples for {inst} under {root / folder}")
        if rows[0]["oct"] is not None:
            votes = {o: sum(r["oct"][o] for r in rows) for o in (-1, 0, 1, 2)}
            shift = 12 * max(votes, key=votes.get)
        else:
            # Files are numbered in equal steps of a minor third: fit one line through the votes.
            orders = np.array([r["order"] for r in rows])
            pitch = np.array([r["named"] for r in rows])
            offs = pitch - orders
            shift, base = 0, int(np.median(offs))
            for r in rows:
                r["named"] = r["order"] + base
        for r in rows:
            want = r["named"] + shift
            f = refine(r.pop("_s"), r.pop("_step"), hz(want))
            got = 69 + 12 * math.log2(f / 440)
            r["midi"] = round(got, 3) if abs(got - want) < 0.7 else float(want)
            r["want"] = want
            r.pop("oct"), r.pop("named"), r.pop("order", None)
        index[inst] = {"kind": kind, "samples": rows}
        lo, hi = min(r["want"] for r in rows), max(r["want"] for r in rows)
        dev = [100 * (r["midi"] - r["want"]) for r in rows]
        print(f"{inst:15s} {len(rows):3d} files  shift {shift:+d}  range {lo}-{hi}  cents {min(dev):+.0f}..{max(dev):+.0f}")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(index))
    return index


@lru_cache(maxsize=1)
def index() -> dict:
    p = CACHE / "samples.json"
    return json.loads(p.read_text()) if p.exists() else build_index()


@lru_cache(maxsize=400)
def _audio(file: str) -> np.ndarray:
    return stereo(load(VSCO / file))


# --- resampling ----------------------------------------------------------------

_TAPS = 16
_PH = 512
_k = np.arange(-_TAPS // 2 + 1, _TAPS // 2 + 1)
_TABLE = np.stack([np.sinc(0.94 * (_k - p / _PH)) * 0.94 * np.kaiser(2 * 2048 + 1, 7.5)[
    np.clip(((_k - p / _PH) / (_TAPS / 2) * 2048 + 2048).astype(int), 0, 4096)] for p in range(_PH + 1)]).astype(np.float32)


@njit(fastmath=True, cache=False)
def _read(src, pos, table, out):
    m, half = len(src), table.shape[1] // 2
    for i in range(len(pos)):
        p = pos[i]
        b = int(p)
        ph = int((p - b) * 512 + 0.5)
        l = r = 0.0
        for k in range(table.shape[1]):
            j = b + k - half + 1
            if 0 <= j < m:
                w = table[ph, k]
                l += src[j, 0] * w
                r += src[j, 1] * w
        out[i, 0] = l
        out[i, 1] = r


def read_at(src: np.ndarray, pos: np.ndarray) -> np.ndarray:
    out = np.empty((len(pos), 2), dtype=np.float32)
    _read(src, pos.astype(np.float64), _TABLE, out)
    return out


# --- playing -------------------------------------------------------------------


class Voice:
    """One instrument with round robins and velocity layers."""

    def __init__(self, name: str):
        d = index()[name]
        self.name, self.kind = name, d["kind"]
        self.by_vel = defaultdict(list)
        for s in d["samples"]:
            self.by_vel[s["vel"]].append(s)
        self.vels = sorted(self.by_vel)
        self.turn = defaultdict(int)

    def pick(self, pitch: float, vel: float) -> dict:
        v = self.vels[min(int(vel * len(self.vels)), len(self.vels) - 1)]
        rows = self.by_vel[v]
        near = min(abs(s["want"] - pitch) for s in rows)
        # A layer with a hole in its range borrows from its neighbours rather than stretching far.
        if near > 4 and len(self.vels) > 1:
            rows = [s for q in self.vels for s in self.by_vel[q]]
            near = min(abs(s["want"] - pitch) for s in rows)
        pool = [s for s in rows if abs(s["want"] - pitch) <= near + 0.01]
        k = (v, pool[0]["want"])
        self.turn[k] += 1
        return pool[self.turn[k] % len(pool)]

    def note(self, pitch, dur, vel=0.5, attack=0.0, release=0.25, skip=0.0, bend=None, cents=0.0, seed=0):
        """Render one note. Returns (audio, lead) where lead is how early it must start to sound on time."""
        s = self.pick(pitch, vel)
        src = _audio(s["file"])
        rate = 2 ** ((pitch - s["midi"] + cents / 100) / 12)
        rng = seeded(self.name, pitch, seed)
        total = n(dur + release) + (0 if self.kind == "s" else n(6.0))
        t = np.arange(total)
        r = np.full(total, rate)
        if self.kind == "s":
            # Slow, tiny pitch drift: players are not machines.
            k = total // (SR // 2) + 2
            drift = np.interp(t, np.arange(k) * (SR // 2), rng.normal(0, 2.2, k))
            r = r * 2 ** (drift / 1200)
        if bend is not None:
            r = r * 2 ** (np.interp(t / SR, *zip(*bend)) / 12)
        pre = min(s["on"], n(0.012))
        start = s["on"] - pre + (s["att"] + n(skip)) * (skip > 0)
        pos = start + np.concatenate([[0.0], np.cumsum(r[:-1])])
        if self.kind == "s":
            a = s["on"] + s["att"] + n(0.5)
            b = max(s["end"] - n(0.25), a + n(0.6))
            b = min(b, len(src) - 64)
            out = self._looped(src, pos, a, b, rng)
        else:
            out = read_at(src, pos)
            total = min(total, int((len(src) - start) / rate))
            out = out[:total]
        g = db(-19 - to_db(s["level"]) * 1.0) if self.kind == "s" else db(-10 - to_db(s["level"]))
        out = out * g
        lead = 0.0 if skip > 0 else min(s["att"] / SR / rate, 0.16) * (0.75 if self.kind == "s" else 1.0) + pre / SR
        if attack > 0:
            k = min(n(attack), len(out))
            out[:k] *= (np.sin(np.linspace(0, math.pi / 2, k)) ** 2).astype(np.float32)[:, None]
        if self.kind == "s":
            k = min(n(release), len(out))
            out[-k:] *= (np.cos(np.linspace(0, math.pi / 2, k)) ** 2).astype(np.float32)[:, None]
        elif release < 5:
            # Damped plucks: let the string ring, then lay a hand on it.
            at = n(dur)
            if at < len(out):
                k = min(n(release), len(out) - at)
                out[at : at + k] *= (np.cos(np.linspace(0, math.pi / 2, k)) ** 2).astype(np.float32)[:, None]
                out = out[: at + k]
        return out, lead

    @staticmethod
    def _looped(src, pos, a, b, rng):
        """Hold a note for ever by crossfading back into its steady part (equal power)."""
        if pos[-1] < b:
            return read_at(src, pos)
        out = np.zeros((len(pos), 2), np.float32)
        xf = min(n(0.7), (b - a) // 3)
        cur = pos.copy()
        i = 0
        first = True
        while i < len(pos):
            stop = int(np.searchsorted(cur, b))
            stop = min(max(stop, i + 1), len(pos))
            seg = read_at(src, cur[i:stop])
            if not first:
                k = min(xf, len(seg))
                seg[:k] *= np.sin(np.linspace(0, math.pi / 2, k)).astype(np.float32)[:, None]
            last = stop >= len(pos)
            if not last:
                k = min(xf, len(seg))
                seg[-k:] *= np.cos(np.linspace(0, math.pi / 2, k)).astype(np.float32)[:, None]
            out[i:stop] += seg
            if last:
                break
            back = max(i + 1, stop - xf)
            to = a + rng.uniform(0, 0.3) * max(b - a - 2 * xf, 0)
            cur = cur - cur[back] + to
            i = back
            first = False
        return out


@lru_cache(maxsize=80)
def voice(name: str) -> Voice:
    return Voice(name)


@lru_cache(maxsize=1)
def hits() -> dict:
    """Unpitched percussion, looked up by a short name."""
    p, v = "Percussion", "VSCO 1 Percussion"
    table = {
        "timp": [f"{p}/Timpani", r"Timpani(\d)_Hit_v(\d)_rr(\d)"],
        "bdrum": [p, r"BDrumNewhit_v(\d)_rr(\d)"],
        "ethnic": [f"{v}/drums/other/ethnic/giant/mallet", r"hit"],
        "ethnic_hand": [f"{v}/drums/other/ethnic/giant/hand", r"hit"],
        "ethnic_stick": [f"{v}/drums/other/ethnic/giant/sticks", r"hit"],
        "tenor": [f"{v}/drums/tenor/tenor_lower", r"tenor"],
        "gong": [f"{v}/varMetal/Gong", r"gong_hit"],
        "gong_roll": [f"{v}/varMetal/Gong", r"gong_roll"],
        "gong_scrape": [f"{v}/varMetal/Gong", r"gong_scrape"],
        "susp": [f"{v}/varMetal/Cymbals/susp", r"susp_hit_softmall_(?!roll)"],
        "susp_roll": [f"{v}/varMetal/Cymbals/susp", r"softmall_roll"],
        "susp_scrape": [f"{v}/varMetal/Cymbals/susp", r"scrape"],
        "anvil": [p, r"Anvil"],
        "bells": ["Miscellania Raw/Misc 2/NepaleseBells", r"fx"],
        "triangle": [f"{v}/varMetal/triangle/1", r"hit"],
        "logdrum": [f"{v}/varWood/log_drum", r"slitdrum"],
    }
    out = {}
    for k, (folder, pat) in table.items():
        out[k] = [f for f in sorted((VSCO / folder).glob("*.wav")) if re.search(pat, f.name)]
    return out


@lru_cache(maxsize=200)
def hit(kind: str, pick: int = 0, contains: str = "") -> np.ndarray:
    """One percussion recording, trimmed to its onset and normalised to a -6 dB peak."""
    pool = [f for f in hits()[kind] if contains in f.name]
    x = stereo(load(pool[pick % len(pool)]))
    e = follow(x, 4)
    on = max(0, int(np.argmax(e > e.max() * 0.06)) - n(0.004))
    x = highpass(x[on:], 22)
    return x * db(-6 - to_db(np.abs(x).max()))
