"""The Mighty Slope, the Gas Fountain, the sea that left, the Lesser Redoubt."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403


def slope() -> Cue:
    """No light at all. Hardly a cue: a pressure, and somebody on the left."""
    c = Cue("slope", 24, lufs=-26, notes="The blind descent. Bring in `left` (0.5) from ch4_110 on, and never explain it.")
    c.layer("base", at=-27).layer("left", at=-33, **{"from": 0.5})
    ground(c, "base", "A1", gain=-8, partials=((0.5, 0), (0.749, -6), (1, -4), (1.498, -14)), move=0.05)
    weather(c, "base", "bdrum", 1, "v5", gain=-13, factor=40, lo=30, hi=420, seed=2)
    drum(c, "base", "gorge", 2, -12).word(BIG, 3, 20, every=8, vel=0.45)
    tr(c, "base", "bass_nv", "gorge", -1, -8).play("r:16 A1:12 r:8 F1:12 r:12 E1:12 r:8 G1:12 r:4", 0, 0.24, attack=3.0, release=2.5)
    # Her instrument, from the nights when they talked. Only on the left, only just there.
    v = tr(c, "left", "violin", "vast", -4, -9, pan=-0.9)
    v.play("E5:8 r:8 D5:6 r:6 B4:8 r:4 C5:6 B4:6 r:8 E5:10 r:4 A4:8 r:6 B4:8", 0, 0.16, attack=2.0, release=2.0)
    return c


FLAME = 14.4  # seconds from one leap of the Fountain to the next: four bars


def gorge() -> Cue:
    """The Gas Fountain breathes in four bars: up for three quarters of one, burning for one, sinking, dark."""
    c = Cue("gorge", 16, notes="The Fountain keeps time with this cue: flame height by (music_time mod 14.4 s) is 0 at 0.0, 1 at 2.7, 1 at 7.2, 0 at 9.9, dark until 14.4.")
    c.layer("base", at=-27).layer("flame", at=-19).layer("dark", at=-23, ref=0.6, **{"from": 1.0})
    chords = ("A2 E3 A3 C4 E4 A4 B4", "F2 C3 A3 C4 F4 A4 E5", "D2 A2 F3 A3 D4 F4 C5", "E2 B2 E3 A3 B3 E4 F#4 B4")
    ground(c, "base", "A1", gain=-13, partials=((0.5, -9), (1, 0), (2, -10)))
    weather(c, "base", "gong_scrape", 1, gain=-19, factor=26, hi=1800, room="gorge", seed=8)
    for i, notes in enumerate(chords):
        bar = i * 4
        v = [x for x in notes.split()]
        swell = [(0, 0.12), (3, 1.0), (8, 0.95), (11, 0.1), (11.5, 0.0), (16, 0.0)]
        tr(c, "flame", "organ_loud", "gorge", -3, 0).play(f"[{' '.join(v[2:])}]:11", bar, 0.5, legato=False, attack=0.6, release=2.0, dyn=swell)
        tr(c, "flame", "organ_loud_ped", "gorge", -4, 0).play(f"{v[0]}:11.2", bar, 0.5, attack=0.3, release=2.0, dyn=swell)
        tr(c, "flame", "organ", "gorge", -2, -5).play(" ".join(f"{T.names(int(midi(x)) + 12)}:.5" for _ in range(5) for x in v[-4:]), bar, 0.4, dyn=swell)
        chorus(c, "flame", [f"{v[-1]}:10.5", f"{v[-2]}:10.5", f"{v[3]}:10.5", f"{v[1]}:10.5"], bar, "a", 0.7, gain=-5, room="gorge", wet=0, dry=-6,
               swell=[(0, 0.2), (0.8, 1.0), (2, 0.95), (2.8, 0.1), (3, 0)], seed=i)
        cymbal(c, "flame", bar + 0.75, i, gain=-17, room="gorge")
        # In the dark between: a low breath, and wood, and nothing that a man could see.
        tr(c, "base", "bass_trem", "gorge", -4, -7).play(f"r:10 {v[0].replace('2', '1') if v[0][0] in 'AEF' else v[0]}:6", bar, 0.34, attack=1.0, release=1.0)
        d = drum(c, "dark", "gorge", -3, -3)
        for t in (10.35, 10.8, 11.7, 12.15, 12.6, 13.05, 13.5, 13.95):
            d.audio(hit("logdrum", int(t * 20), "slitdrum0"), bar, -6 if t < 13 else -3, offset=t - 0)
        tr(c, "dark", "cellos_trem", "gorge", -5, -6).play(f"r:10.5 [{v[1]} {T.names(int(midi(v[1])) + 1)}]:5.5", bar, 0.45, legato=False, attack=1.4, release=0.3)
    # The small gas-fires, each with its one soft word.
    c.track("base", "glock", pan=-0.4, gain=-23, send={"gorge": -1}).play("r:12 B5:.5 E6:3.5 r:14 A5:2 r:13 E6:.5 C6:2.5 r:13 F#5:3", 0, 0.24)
    return c


def dry_sea() -> Cue:
    """'So this was the sea that left.' She told him about it, and here it is."""
    c = Cue("dry_sea", 16, lufs=-21, notes="The dry sea and the shells.")
    c.layer("base")
    ch = "Fmaj7:4 G/B:4 Am9:4 Em7:4 Fmaj7:4 C/E:4 Dm7:4 G:4 Am9:4 D/F#:4 Fmaj7:4 C/E:4 Dm7:4 Em7:4 Fmaj7:4 G:4"
    pad(c, "base", ch, 0, 0.24, gain=-3, wet=-5, dyn=[(0, 0.4), (24, 0.8), (32, 0.6), (48, 0.95), (64, 0.4)])
    tr(c, "base", "harp", "vast", -5, 1).play(T.rolled(ch, (0, 2, 4, 6, 7, 6, 5, 3), 41, 79), 0, 0.3)
    tr(c, "base", "clarinet", "vast", -5, -4).play("r:8 C5:1 B4:.5 G4:.5 A4:2 | G4:4 | r:8 | F4:1 A4:.5 C5:.5 D5:2 | D5:4 | r:8 | r:16 | A4:1 C5:.5 B4:.5 A4:2 | B4:4", 0, 0.32)
    tr(c, "base", "violin", "vast", -4, -7).play("r:16 A5:1 G5:.5 E5:.5 C5:2 | E5:1 D5:.5 C5:.5 G5:2 | r:8 | E5:1.5 G5:.5 B5:2 | A5:1 F#5:.5 E5:.5 D5:2 | C5:1 E5:.5 G5:.5 A5:2 | G5:4 | r:16", 0, 0.32)
    low(c, "base", ch, 0, 0.28, gain=-7)
    # The sea itself, remembered.
    chorus(c, "base", ["r:32 C5:4 A4:4 C5:4 C5:4 A4:4 B4:4 A4:4 B4:4", "r:32 E4:4 F#4:4 A4:4 G4:4 F4:4 G4:4 E4:4 D4:4", "", ""], 0, "u", 0.42, gain=-8, wet=0, dry=-8, counts=(8, 8, 0, 0))
    return c


def lesser() -> Cue:
    """The Dark Pyramid. A hollow where the Redoubt's hymn used to be."""
    c = Cue("lesser", 24, lufs=-22, notes="0 wreckage, 0.5 what they left behind (the wall, the drawing, the slate), 1 the sleeper is near.")
    c.layer("base", at=-26).layer("memory", at=-26, **{"from": 0.5, "until": 0.75}).layer("sleeper", at=-23, ref=0.6, **{"from": 1.0})
    ground(c, "base", "A1", gain=-14, partials=((0.5, -11), (1, 0), (1.5, -12), (2, -14)))
    weather(c, "base", "gong_scrape", 0, gain=-18, factor=30, hi=2000, room="hollow", seed=5)
    drum(c, "base", "hollow", 0, -13).word(TIMP, 1, 22, every=6, vel=0.3)
    # The outline of the hymn, with the inside missing: only fifths, on one old organ stop.
    tr(c, "base", "organ", "hollow", -1, -12).play("[A2 E3]:8 r:4 [C3 G3]:4 [D3 A3]:4 [F2 C3]:4 r:8 [E2 B2]:8 r:8 [A2 E3]:8 r:4 [G2 D3]:4 [F2 C3]:8 r:4 [E2 B2]:8 r:4", 0, 0.3, legato=False, attack=1.5, release=2.0)
    glint(c, "base", [(5, "E5", 0.6), (27, "G5", 0.6), (50, "D5", 0.6), (73, "B4", 0.6)], gain=-20, room="hollow", seconds=9)
    # What they left: a child's instrument, not quite in time, and it knows a little of her tune.
    toy = c.track("memory", "glock", pan=0.15, gain=-13, send={"hollow": -3}, loose=3.0)
    toy.play(f"r:8 {T.bars(T.HALF, 1)} r:12 {T.bars(T.HALF, 1, 2)} r:12 {T.bars(T.HALF, 3)} G4:2? r:10 {T.bars(T.HALF, 1, 2)}", 0, 0.3, transpose=24)
    tr(c, "memory", "harp", "hollow", -4, -4).play("A2:4 E3:4 r:4 C3:4 r:4 D3:4 r:4 F2:4 C3:4 r:4 E3:4 r:4 G2:4 D3:4 r:4 A2:4 E3:4 r:4 F2:4 C3:4 r:8 E2:4 B2:4", 0, 0.27)
    pad(c, "memory", "Am:8 C:4 Dm:4 F:8 Em:8 Am:8 C:4 G:4 F:8 Em:8 Am:8 F:8 Em:8 Am:8", 0, 0.17, insts=("violas", "cellos"), ranges=((55, 65), (48, 57)), gain=-4, room="hollow", wet=-2, dark=0.5)
    # Something breathes in the building: in for a bar, out for a bar.
    s = [(b, 0.25 + 0.75 * (b % 2)) for b in range(25)]
    tr(c, "sleeper", "bass_nv", "hollow", -3, -1).play("[A1 A#1]:8 " * 12, 0, 0.35, legato=False, attack=1.5, release=1.5).swell(*s)
    tr(c, "sleeper", "tuba", "hollow", -3, -7).play("F1:8 E1:8 F1:8 G#1:8 F1:8 E1:8 A1:8 G#1:8 F1:8 E1:8 F1:8 E1:8", 0, 0.34, attack=1.5, release=1.5).swell(*s)
    drum(c, "sleeper", "hollow", -3, -7).word(BIG, 0, 24, every=2, vel=0.5)
    return c


def windows() -> Cue:
    """For ten seconds every window in the pyramid is lit. They have all come home."""
    c = Cue("windows", 4, loop=False, tail=10, notes="Once, with the conduit (ch5_100). The lights are full at 1.8 s and die from 9 s.")
    c.layer("base")
    rise = [(0, 0.2), (2, 1.0), (9, 0.95), (13, 0.25), (16, 0.0)]
    for inst, line, g in (("violins", "[E5 A5]:2 [F#5 A5]:2 [A5 C6]:4 [G5 B5]:4 [E5 A5]:4", -4), ("violas", "[C4 E4]:2 [D4 F#4]:2 [C4 F4]:4 [D4 G4]:4 [E4 B4]:4", -5),
                          ("cellos", "[C3 G3]:2 [D3 A3]:2 [F2 C3]:4 [G2 D3]:4 [A2 E3]:4", -4), ("horn", "E4:2 F#4:2 A4:4 B4:4 A4:4", -4), ("bass", "C2:2 D2:2 F1:4 G1:4 A1:4", -5)):
        tr(c, "base", inst, "hollow", -3, g).play(line, 0, 0.55, legato="[" not in line, attack=0.5, release=1.5, dyn=rise)
    chorus(c, "base", ["E5:2 F#5:2 A5:4 G5:4 E5:4", "C5:2 A4:2 C5:4 D5:4 B4:4", "G4:2 F#4:2 F4:4 G4:4 E4:4", "C3:2 D3:2 F3:4 G2:4 A2:4"], 0, "a", 0.75, gain=0, room="hollow", wet=-1, dry=-3,
           swell=[(0, 0.2), (0.5, 1.0), (2.3, 0.95), (3.2, 0.3), (4, 0)])
    tr(c, "base", "harp", "hollow", -3, 0).play(T.rolled("C:2 D:2 Fmaj7:4 G:4", (0, 1, 2, 3, 4, 5, 6, 7), 48, 88, 0.25), 0, 0.42)
    cymbal(c, "base", 0.5, 1, gain=-15, room="hollow")
    c.track("base", "glock", gain=-16, send={"hollow": -2}).play("r:2 A5:.5 E6:.5 B6:1 C7:1 A6:1 E6:2", 0, 0.35)
    return c


CUES = [slope, gorge, dry_sea, lesser, windows]
