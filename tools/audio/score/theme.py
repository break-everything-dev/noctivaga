"""Mirdath's theme, and the harmony it lives in.

The tune is built on the Master-Word: long, short-short, very long (DOOM . . DOOM da DOOM).
She has been beating it to him since the first bar; nobody says so out loud.

HALF is all that anybody living knows. It climbs, reaches the seventh of the scale, one step short
of home, and stops. It never touches the third, so the harmony underneath decides whether it is
day (C sharp) or night (C natural) and the hummed notes are the same all through the game.

FALSE is what the House of Silence makes of it: it turns back down at once, sweetens everything
with the third the tune had left out, and is home two bars too early.

TRUE takes the one step up that was missing, and goes on rising. It ends an octave above where
she began. Nothing before the last scene may quote it, not even in passing.
"""

from __future__ import annotations

import itertools
import re

HALF = [
    "A3:1 B3:.5 D4:.5 E4:2",
    "F#4:1 E4:.5 D4:.5 B3:2",
    "A3:1 B3:.5 D4:.5 E4:1 F#4:1",
    "G4:2.5?",  # and there it stops
]
FALSE = [
    "G4:1 F#4:.5 E4:.5 C#4:2",
    "D4:1 C#4:.5 B3:.5 A3:2",
]
TRUE = [
    "G4:2 A4:2",
    "B4:1 A4:.5 F#4:.5 E4:2",
    "F#4:1 E4:.5 F#4:.5 A4:2",
    "B4:1 A4:.5 B4:.5 C#5:1 B4:1",
    "A4:4",
]

NIGHT_CHORDS = "Am9:4 D/F#:2 Em7:2 Am:2 D:2 G:4"
DAY_CHORDS = "A:4 D/F#:2 Em7:2 A/C#:2 D:2 G:4"
FALSE_CHORDS = "Gmaj7:1 F#m7:1 Amaj7/C#:2 Dmaj7:1 E7:1 Amaj9:2"
TRUE_CHORDS = "G:2 A:2 G:2 A:2 D:2 F#m:2 D:2 E:2 A:4"

# "We are still here" falls on the four beats of the Word. The Redoubt sings it as a chorale.
STILL_HERE = "E4:1 E4:.5 F#4:.5 A4:2"
# What the land has instead of a tune: a step down that never arrives.
LAND = "C3:3 B2:5 r:4 E3:3 D3:5"


def bars(lines, *which) -> str:
    """Bars of a melody by number (from 1); everything if none are named."""
    return " ".join(lines[i - 1] for i in which) if which else " ".join(lines)


QUALITY = {
    "": (0, 4, 7), "m": (0, 3, 7), "5": (0, 7), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "7": (0, 4, 7, 10),
    "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "sus4": (0, 5, 7), "sus2": (0, 2, 7), "add9": (0, 4, 7, 2),
    "m9": (0, 3, 7, 2), "maj9": (0, 4, 11, 2), "dim": (0, 3, 6), "mb6": (0, 3, 7, 8), "7sus4": (0, 5, 7, 10),
    "mmaj7": (0, 3, 7, 11), "aug": (0, 4, 8), "lyd": (0, 4, 6, 11), "phr": (0, 1, 7), "m11": (0, 3, 5, 10),
}
PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
NOTE = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def chord(name: str):
    """'Bbmaj7/D' -> (pitch classes, bass pitch class)"""
    m = re.fullmatch(r"([A-G][#b]?)([a-z0-9]*)(?:/([A-G][#b]?))?", name)
    if not m or m[2] not in QUALITY:
        raise ValueError(f"unknown chord {name}")
    pc = lambda s: (PC[s[0]] + s.count("#") - s.count("b")) % 12
    root = pc(m[1])
    return [(root + i) % 12 for i in QUALITY[m[2]]], pc(m[3]) if m[3] else root


def names(midi: int) -> str:
    return f"{NOTE[midi % 12]}{midi // 12 - 1}"


def voices(progression: str, ranges, tie=True) -> list[str]:
    """Lead a progression smoothly through voices with the given (low, high) ranges, top first.

    Every chord tone is covered when there are enough voices; common tones are held.
    """
    seq = [(t.rsplit(":", 1)[0], float(t.rsplit(":", 1)[1])) for t in progression.split()]
    prev, chosen = None, []
    for name, _ in seq:
        if name == "r":
            chosen.append(None)
            continue
        pcs, _ = chord(name)
        options = [[p for p in range(lo, hi + 1) if p % 12 in pcs] for lo, hi in ranges]
        best, cost = None, 1e9
        for v in itertools.product(*options):
            if any(a <= b for a, b in zip(v, v[1:])):
                continue
            c = 6.0 * (len(set(pcs)) - len({p % 12 for p in v})) if len(v) >= len(set(pcs)) else 3.0 * (len(v) - len({p % 12 for p in v}))
            # The third tells the listener where we are: do not lose it, do not double it.
            if len(pcs) > 2:
                third = sum(p % 12 == pcs[1] for p in v)
                c += 4.0 if third == 0 else 1.5 * (third - 1)
            if prev:
                c += sum(abs(a - b) + (2.5 if abs(a - b) > 4 else 0) for a, b in zip(v, prev))
                # Avoid parallel fifths and octaves between any pair.
                for i, j in itertools.combinations(range(len(v)), 2):
                    if v[i] != prev[i] and (v[i] - v[j]) % 12 in (0, 7) and (prev[i] - prev[j]) == (v[i] - v[j]):
                        c += 2.0
            else:
                c += sum(abs(a - (lo + hi) / 2) * 0.4 for a, (lo, hi) in zip(v, ranges))
            c += sum(0.8 for a, b in zip(v, v[1:]) if a - b < 3) + sum(0.3 * max(0, a - b - 9) for a, b in zip(v, v[1:]))
            if c < cost:
                best, cost = v, c
        prev = best
        chosen.append(best)
    out = []
    for i in range(len(ranges)):
        toks = []
        for (name, beats), v in zip(seq, chosen):
            p = "r" if v is None else names(v[i])
            if tie and toks and toks[-1][0] == p and toks[-1][1] + beats <= 8:
                toks[-1][1] += beats
            else:
                toks.append([p, beats])
        out.append(" ".join(f"{p}:{b:g}" for p, b in toks))
    return out


def bassline(progression: str, low=28, high=45) -> str:
    out = []
    prev = None
    for t in progression.split():
        name, beats = t.rsplit(":", 1)
        if name == "r":
            out.append(["r", float(beats)])
            continue
        pc = chord(name)[1]
        opts = [p for p in range(low, high + 1) if p % 12 == pc]
        p = min(opts, key=lambda q: abs(q - (prev if prev is not None else (low + high) / 2 - 2)))
        if prev == p and out and out[-1][1] + float(beats) <= 8:
            out[-1][1] += float(beats)
        else:
            out.append([names(p), float(beats)])
        prev = p
    return " ".join(f"{p}:{b:g}" for p, b in out)


def rolled(progression: str, pattern=(0, 1, 2, 3, 4, 3, 2, 1), low=50, high=81, unit=0.5) -> str:
    """Broken chords (harp): pattern indexes the chord tones stacked upward from `low`."""
    out = []
    for t in progression.split():
        name, beats = t.rsplit(":", 1)
        pcs, bass = chord(name)
        stack = [p for p in range(low, high + 1) if p % 12 in pcs]
        for i in range(int(round(float(beats) / unit))):
            k = pattern[i % len(pattern)]
            out.append("r:%g" % unit if k is None else f"{names(stack[min(k, len(stack) - 1)])}:{unit:g}")
    return " ".join(out)

# The Redoubt's chorale: four bars grown out of STILL_HERE, soprano and chords.
CHORALE = "E4:1 E4:.5 F#4:.5 A4:2 | G4:1 G4:.5 A4:.5 B4:2 | C5:1 C5:.5 B4:.5 A4:2 | B4:4"
CHORALE_CHORDS = "C:1.5 D:.5 F:2 Em:1.5 F:.5 G:2 Am:1.5 G:.5 F:2 Esus4:4"
CHORALE_HOME = "E4:1 E4:.5 F#4:.5 A4:2 | G4:1 G4:.5 A4:.5 B4:2 | C5:1 B4:.5 A4:.5 B4:2 | A4:4"
CHORALE_HOME_CHORDS = "C:1.5 D:.5 F:2 Em:1.5 F:.5 G:2 Fmaj7:1.5 F:.5 G:2 A5:4"
