"""The Calling of the Millions. Every section starts on a bar; the game steps through them."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403

FIST = (("ethnic", ""), ("tenor", "_mp_"))
METAL = (("anvil", "Hit1_v1"), ("anvil", "Hit1_v1"))


def mile_dread() -> Cue:
    """Carrying her. A march that cannot hurry. The whole Land is awake."""
    c = Cue("mile_dread", 16, notes="0 carrying, 0.5 the Laughter and the ear, 1 hounds on both sides.")
    c.layer("base", at=-21).layer("awake", at=-22, **{"from": 0.5}).layer("hounds", at=-19, ref=0.7, **{"from": 1.0})
    ch = "Am:8 F/A:8 Dm/A:8 E:8 Am:8 Bbmaj7:8 Dm7:8 Esus4:4 E:4"
    # His step: heavy, and the weight arriving after it.
    d = drum(c, "base", wet=-4, gain=-2)
    for b in range(16):
        for t, k in ((0.0, 1.0), (1.8, 0.8)):
            d.audio(hit("bdrum", b * 2 + (t > 0), "v3"), b, -5 + 3 * k, offset=t)
            d.audio(hit("tenor", b, "_mp_"), b, -17, offset=t + 0.9)
    drum(c, "base", wet=0, gain=-9).word(BIG, 0, 16, every=4, vel=0.6)
    low(c, "base", ch, 0, 0.42, gain=-1, lo=28, hi=43)
    pad(c, "base", ch, 0, 0.32, insts=("violas", "cellos", "cellos"), ranges=((52, 64), (45, 57), (38, 48)), gain=-3, dark=0.3, dyn=[(0, 0.7), (24, 0.95), (32, 0.7), (56, 1.0), (64, 0.7)])
    tr(c, "base", "horn", "vast", -4, -5).play("r:4 E4:3 D4:1 | C4:4 | r:4 | F4:3 E4:1 | D4:4 | r:4 | G#3:3 B3:1 | C4:4 | r:4 | D4:3 F4:1 | E4:4 | r:4 | F4:3 D4:1 | E4:4 | r:4", 0, 0.42)
    tr(c, "awake", "violins_trem", "vast", -5, -5).play("[E5 A5]:8 [F5 A5]:8 [F5 A5]:8 [E5 G#5]:8 [E5 A5]:8 [F5 A#5]:8 [F5 C6]:8 [E5 A5]:4 [E5 G#5]:4", 0, 0.4, legato=False)
    tr(c, "awake", "trombone", "vast", -5, -4).play("r:8 F3:3 E3:1 | C3:4 | r:8 | E3:3 F3:1 | G#3:4 | r:8 | A#3:3 A3:1 | F3:4 | r:4 A3:4 | B3:4 | G#3:4", 0, 0.5)
    weather(c, "awake", "gong_roll", 0, gain=-15, factor=6, hi=3000, swell=[(0, 0.4), (6, 1.0), (8, 0.4), (14, 1.0), (16, 0.4)])
    tr(c, "hounds", "cellos_spic", "vast", -9, 1).play(T.rolled(ch, (1, 1, 2, 1, 1, 3, 2, 1), 45, 60), 0, 0.5)
    tr(c, "hounds", "violas_spic", "vast", -9, 0).play(T.rolled(ch, (2, 3, 2, 1, 2, 3, 4, 3, 2, 3, 2, 1, 2, 1, 2, 3), 52, 69, 0.25), 0, 0.44)
    drum(c, "hounds", wet=-5, gain=-1).word(SKIN, 0, 16, vel=0.75).word(TIMP, 0, 16, vel=0.65)
    tr(c, "hounds", "trombone_stac", "vast", -7, -2).play("r:1.5 [A2 E3]:.5 [A2 E3]:1 r:1 " * 16, 0, 0.55, legato=False)
    return c


def mile_seen() -> Cue:
    """'You are seen.' The Tower speaks in light, and the hymn comes over the dunes."""
    c = Cue("mile_seen", 12, notes="From ch7_070. The march goes on under it.")
    c.layer("base")
    ch = f"{T.CHORALE_CHORDS} {T.CHORALE_HOME_CHORDS} Fmaj7:4 C/E:4 Dm7:4 Esus4:4"
    d = drum(c, "base", wet=-4, gain=-4)
    for b in range(12):
        for t in (0.0, 1.8):
            d.audio(hit("bdrum", b * 2 + (t > 0), "v3"), b, -4, offset=t)
    low(c, "base", ch, 0, 0.4, gain=-3, lo=28, hi=43)
    chorale(c, "base", 0, ("horn", "violas", "cellos"), vel=0.42, gain=-2, wet=-2, dyn=[(0, 0.6), (9, 0.95), (16, 0.6)])
    chorale(c, "base", 4, ("violins", "violas", "cellos"), home=True, vel=0.45, gain=-2, wet=-5, transpose=12, inner=((60, 71), (48, 58)), dyn=[(0, 0.6), (9, 1.0), (16, 0.6)])
    tr(c, "base", "trumpet_far", "vast", 0, -9).play(T.CHORALE_HOME, 4, 0.4, transpose=12)
    pad(c, "base", "Fmaj7:4 C/E:4 Dm7:4 Esus4:4", 8, 0.34, gain=-3, dyn=[(0, 0.7), (8, 0.9), (16, 0.5)])
    tr(c, "base", "horn", "vast", -2, -4).play("A3:1 C4:.5 D4:.5 E4:2 | G4:1 E4:.5 D4:.5 E4:2 | F4:1 E4:.5 D4:.5 A3:2 | B3:4", 8, 0.42)
    # The Set Speech: long and short flashes, high, plain, exactly in time.
    f = c.track("base", "glock", pan=0.0, gain=-14, send={"vast": -3})
    f.play("E6:1 E6:.5 E6:.5 E6:2 | r:4 | E6:1 E6:.5 E6:.5 E6:2 | r:4 | " * 3, 0, 0.34)
    return c


def mile_many() -> Cue:
    """One, then a hundred, then a million. Their fists beat the Word and their own three words are the tune."""
    c = Cue("mile_many", 16, notes="0 one window, 0.35 a hundred, 0.7 thousands, 1 all of them. Start it on the bar after Corin (or the Master) has beaten the Word. Voices: ch7_150 to 170 fall on bars.")
    c.layer("base", at=-27).layer("hundred", at=-24, **{"from": 0.35}).layer("thousands", at=-20, **{"from": 0.7}).layer("millions", at=-17, **{"from": 1.0})
    ch = f"{T.CHORALE_CHORDS} {T.CHORALE_HOME_CHORDS} {T.CHORALE_CHORDS} {T.CHORALE_HOME_CHORDS}"
    one = drum(c, "base", wet=-2, gain=-3)
    one.word((("bdrum", "v3"), ("bdrum", "v2")), 0, 16, vel=0.7)
    low(c, "base", ch, 0, 0.26, inst="cellos", lo=36, hi=48, gain=-6)
    # A hundred: many small, unequal hands on metal and wood, near enough together to be one thing.
    rng = seeded("hands")
    for stem, count, spread, gain, kinds in (("hundred", 9, 0.022, -13, ("tenor", "ethnic_hand", "bdrum")), ("thousands", 20, 0.034, -13, ("ethnic", "bdrum", "tenor", "ethnic_hand"))):
        d = drum(c, stem, wet=-1, gain=gain)
        for b in range(16):
            for t, w in ((0, 1.0), (0.9, 0.9), (1.35, 0.45), (1.8, 1.0)):
                for k in range(count):
                    x = hit(kinds[k % len(kinds)], int(rng.integers(0, 40)))
                    p = rng.uniform(-0.9, 0.9)
                    d.audio(x * np.array([1 - max(0, p), 1 + min(0, p)], np.float32), b, -14 * (1 - w) + rng.uniform(-5, 0), offset=max(0, t + rng.normal(0.004, spread)))
    sung_chorale(c, "hundred", 0, vowel="o", dyn=0.5, gain=-4, counts=(3, 3, 4, 4), wet=-3)
    sung_chorale(c, "hundred", 4, home=True, vowel="o", dyn=0.55, gain=-4, counts=(3, 3, 4, 4), wet=-3)
    sung_chorale(c, "hundred", 8, vowel="o", dyn=0.5, gain=-4, counts=(3, 3, 4, 4), wet=-3, seed=2)
    sung_chorale(c, "hundred", 12, home=True, vowel="o", dyn=0.55, gain=-4, counts=(3, 3, 4, 4), wet=-3, seed=2)
    for bar, home in ((0, False), (4, True), (8, False), (12, True)):
        sung_chorale(c, "thousands", bar, home=home, vowel="a", dyn=0.72, gain=-1, counts=(12, 11, 11, 12), wet=-1, seed=3 + bar)
        chorale(c, "thousands", bar, ("horn", "horn", "trombone"), home=home, vel=0.5, gain=-5, wet=-3, bass="tuba")
        # All of them: organ, brass, both octaves, and the walls of the Pyramid itself.
        sung_chorale(c, "millions", bar, home=home, vowel="a", dyn=0.9, gain=1, counts=(16, 14, 14, 16), wet=0, seed=20 + bar)
        chorale(c, "millions", bar, ("violins", "violins", "violas"), home=home, vel=0.62, gain=-2, wet=-4, transpose=12, inner=((62, 74), (55, 65)), bass="bass")
        chorale(c, "millions", bar, ("trumpet", "horn", "trombone"), home=home, vel=0.62, gain=-4, wet=-3, transpose=12, inner=((57, 69), (45, 57)), bass="tuba")
    for i, line in enumerate(T.voices(ch, [(64, 76), (57, 67), (45, 56)])):
        tr(c, "millions", "organ_loud", "vast", -4, -6).play(line, 0, 0.5)
    tr(c, "millions", "organ_loud_ped", "vast", -5, -3).play(T.bassline(ch, 29, 45), 0, 0.5)
    drum(c, "millions", wet=-2, gain=2).word(BIG, 0, 16, vel=0.95).word((("gong", "_mf_"), ("gong", "_p_")), 0, 16, every=4, vel=0.6, skip=(1, 2, 3))
    return c


def mile_guns() -> Cue:
    """After the loudest sound since the world broke open. Running fire, and the Gate."""
    c = Cue("mile_guns", 12, notes="From ch7_270 until the Gate opens (then `mile_gate`). 1 while they are still being chased.")
    c.layer("base", at=-19).layer("chase", at=-20, **{"from": 1.0})
    ch = "Am:4 F:4 C:4 G/B:4 Am:4 F:4 Dm:4 E:4 F:4 G:4 Am:4 Esus4:4"
    d = drum(c, "base", wet=-4, gain=0)
    d.word(BIG, 0, 12, vel=0.85).word(SKIN, 0, 12, vel=0.75)
    pad(c, "base", ch, 0, 0.5, gain=-2, wet=-6, ranges=((64, 76), (57, 67), (48, 59)), dyn=[(0, 0.8), (24, 0.95), (40, 1.0), (48, 0.8)])
    low(c, "base", ch, 0, 0.55, gain=-1, lo=28, hi=43)
    tr(c, "base", "horn", "vast", -4, -2).play("E4:1 E4:.5 F4:.5 A4:2 | C5:3 A4:1 | G4:1 E4:.5 G4:.5 C5:2 | B4:4 | E4:1 E4:.5 F4:.5 A4:2 | C5:3 D5:1 | F4:1 A4:.5 D5:.5 F5:2 | E5:4 | C5:1 C5:.5 A4:.5 F4:2 | D5:1 D5:.5 B4:.5 G4:2 | E5:4 | B4:4".replace("F5", "D5"), 0, 0.6)
    tr(c, "base", "trombone", "vast", -4, -2).play("A2:4 F2:4 C3:4 B2:4 A2:4 F2:4 D3:4 E3:4 F3:4 G3:4 A3:4 E3:4", 0, 0.62)
    tr(c, "chase", "violins_spic", "vast", -8, 1).play(T.rolled(ch, (3, 2, 3, 4, 3, 2, 3, 1, 3, 4, 5, 4, 3, 4, 3, 2), 57, 84, 0.25), 0, 0.56)
    tr(c, "chase", "cellos_spic", "vast", -8, 1).play(T.rolled(ch, (1, 1, 2, 1, 1, 3, 2, 1), 45, 62), 0, 0.56)
    tr(c, "chase", "trumpet_mute", "vast", -4, -6).play("r:4 r:1.5 C5:.5 C5:1 A4:1 | r:4 | r:1.5 D5:.5 D5:1 B4:1 | r:4 | r:1.5 C5:.5 C5:1 A4:1 | r:4 | r:1.5 B4:.5 B4:1 G#4:1 | r:4 | r:1.5 D5:.5 D5:1 G5:1 | E5:4 | r:4", 0, 0.55)
    drum(c, "chase", wet=-5, gain=-2).word(TIMP, 0, 12, vel=0.8)
    return c


def mile_gate() -> Cue:
    """An army walks out, and then it is over, and nobody will touch him."""
    c = Cue("mile_gate", 14, loop=False, tail=9, notes="Once, on ch7_280. It thins from bar 8 and has gone by bar 14: 'Let me listen' must be heard in silence.")
    c.layer("base")
    up = [(0, 0.7), (9, 1.0), (15, 0.9), (17, 0.7)]
    for bar, home in ((0, False), (4, True)):
        chorale(c, "base", bar, ("trumpet", "horn", "trombone"), home=home, vel=0.62, gain=-3, wet=-4, transpose=12, inner=((57, 69), (45, 57)), bass="tuba", dyn=up)
        chorale(c, "base", bar, ("violins", "violins", "violas"), home=home, vel=0.6, gain=-2, wet=-5, transpose=12, inner=((62, 74), (55, 65)), bass="bass", dyn=up)
        sung_chorale(c, "base", bar, home=home, vowel="a", dyn=0.85, gain=0, wet=-1, seed=bar)
    drum(c, "base", wet=-4, gain=0).word(BIG, 0, 8, vel=0.85).word(SKIN, 0, 8, vel=0.7)
    cymbal(c, "base", 4, 0, gain=-12)
    # What the walls saw: a man, and what he is carrying.
    ch = "Fmaj7:4 C/E:4 Dm7:4 Am:4 Fmaj7:4 Esus4:4"
    pad(c, "base", ch, 8, 0.24, gain=-2, wet=-4, dark=0.4, dyn=[(0, 0.7), (10, 0.55), (20, 0.3), (24, 0.0)])
    tr(c, "base", "clarinet", "vast", -4, -5).play("A4:1 C5:.5 A4:.5 G4:2 | E4:1 D4:.5 C4:.5 E4:2 | F4:4 | r:4 | r:2 A3:1 B3:.5 D4:.5 | E4:2 r:2", 8, 0.3, dyn=[(0, 0.8), (16, 0.6), (22, 0.0)])
    drum(c, "base", wet=-2, gain=-10).word(SKIN, 8, 4, every=2, vel=0.4)
    return c


CUES = [mile_dread, mile_seen, mile_many, mile_guns, mile_gate]
