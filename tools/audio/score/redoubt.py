"""The Last Redoubt: a whole people, and leaving them."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403


def redoubt() -> Cue:
    """The Tower. Vast and humane; a hundred instruments whispering."""
    c = Cue("redoubt", 32, notes="0 the watch as usual, 0.5 people, 1 the Great Spy-Glass.")
    c.layer("base", at=-23).layer("people", at=-21, ref=1.0, **{"from": 0.5}).layer("glass", at=-22, ref=0.6, **{"from": 1.0})
    a = "Am9:8 Fmaj7:8 C/E:4 G:4 Dm7:4 Esus4:4"
    b = "Fmaj7:8 C:4 G/B:4 Am7:4 D/F#:4 Fmaj7:4 G:4"
    ch = f"{a} {b} {a} {b}"
    pad(c, "base", ch, 0, 0.27, gain=-3, wet=-6, insts=("violas", "cellos", "cellos"), ranges=((57, 69), (50, 60), (43, 53)),
        dyn=[(0, 0.6), (24, 0.85), (32, 0.6), (56, 0.95), (64, 0.6), (88, 0.85), (96, 0.6), (120, 0.95), (128, 0.6)])
    low(c, "base", ch, 0, 0.3, gain=-5)
    # The instruments: tiny, irregular, each with its own small opinion.
    g = c.track("base", "glock", pan=0.5, gain=-21, send={"tower": -4, "vast": -8})
    g2 = c.track("base", "marimba", pan=-0.55, gain=-22, send={"tower": -4, "vast": -10})
    rng = seeded("instruments")
    for t, notes, k in ((g, ["E6", "B6", "A6", "D7", "G6"], 46), (g2, ["A3", "E4", "B4", "D5", "G4"], 54)):
        for beat in sorted(rng.uniform(0, 127, k)):
            t.play(f"{rng.choice(notes)}:.25", bar=round(beat * 4) / 16, vel=float(rng.uniform(0.12, 0.4)))
    drum(c, "base", wet=-3, gain=-11).word(BIG, 0, 32, every=4, vel=0.5)

    # People: the hymn, passed between horns and cellos, never hurried.
    chorale(c, "people", 4, ("cellos", "violas", "bassoon"), vel=0.42, gain=-3, dyn=[(0, 0.6), (8, 0.95), (13, 0.8), (16, 0.4)], inner=((57, 67), (43, 52)))
    chorale(c, "people", 12, ("horn", "horn", "trombone"), vel=0.4, gain=-4, wet=-3, dyn=[(0, 0.6), (9, 1.0), (14, 0.7), (16, 0.35)], bass="tuba", home=True)
    chorale(c, "people", 20, ("violins", "violas", "cellos"), vel=0.44, gain=-3, dyn=[(0, 0.6), (9, 1.0), (14, 0.7), (16, 0.35)], bass="bass", transpose=12, inner=((60, 71), (48, 58)))
    tr(c, "people", "clarinet", "vast", -5, -6).play("r:4 C5:1 B4:.5 A4:.5 G4:2 | E4:4", 9, 0.32)
    tr(c, "people", "oboe", "vast", -5, -8).play("r:4 E5:1 D5:.5 C5:.5 B4:2 | A4:4 | r:4 | r:4 C5:1 B4:.5 G4:.5 E4:3 r:1", 17, 0.32)
    tr(c, "people", "flute", "vast", -4, -6).play("E5:1 G5:.5 A5:.5 B5:2 | A5:1 G5:.5 E5:.5 D5:2 | E5:4 | r:4", 26, 0.34)

    # The Glass: the whole Land laid out, very far down.
    pad(c, "glass", ch, 0, 0.3, insts=("violins_trem", "violins_trem"), ranges=((81, 93), (74, 84)), gain=-15, wet=-3, dyn=[(0, 0.5), (40, 0.9), (64, 0.5), (104, 1.0), (128, 0.5)])
    tr(c, "glass", "harp", "vast", -4, -3).play(T.rolled(ch, (0, 2, 4, 6, 7, 6, 4, 2), 45, 88, 0.5), 0, 0.27)
    for bar, line in ((0, "E5:8 C5:4 B4:4"), (8, "C5:8 E5:4 D5:4"), (16, "B4:8 C5:4 E5:4"), (24, "A4:4 C5:4 B4:4 D5:4")):
        chorus(c, "glass", [line, "", "", ""], bar, "u", 0.42, gain=-8, wet=0, dry=-6, counts=(8, 0, 0, 0), swell=[(0, 0.4), (2, 0.9), (4, 0.4)])
    return c


def nights() -> Cue:
    """Two people who have never met, talking in the dark. He is the clarinet and she is the violin."""
    c = Cue("nights", 24, lufs=-21, notes="Their conversations. 0 for the first answer, 0.5 once they are friends. Stop it dead (fade 0) when she is cut off.")
    c.layer("base", at=-24).layer("friends", at=-23, **{"from": 0.5})
    ch = "Fmaj7:4 C/E:4 Dm7:4 Am7:4 Fmaj7:4 G:4 Am9:8 Dm7:4 Em7:4 Fmaj7:4 C:4 Dm7:4 G:4 C:8 Fmaj7:4 Em7:4 Dm7:4 Am7:4 Bbmaj7:4 F/A:4 Esus4:8"
    pad(c, "base", ch, 0, 0.2, gain=-3, room="aether", wet=-8, dark=0.3, dyn=[(0, 0.4), (24, 0.8), (48, 0.6), (72, 0.9), (96, 0.4)], ranges=((64, 76), (57, 67), (48, 59)))
    ground(c, "base", "A1", gain=-26)
    glint(c, "base", [(3, "E6", 0.7), (21, "B5", 0.6), (39, "C6", 0.7), (57, "G5", 0.6), (75, "A5", 0.7)], gain=-24, seconds=8)
    tr(c, "base", "harp", "aether", -9, 0).play(T.rolled(ch, (0, None, 2, None, 4, None, 3, None), 45, 76), 0, 0.26)
    him = tr(c, "friends", "clarinet", "hall", -7, -5, pan=0.3)
    her = tr(c, "friends", "violin", "aether", -7, -7, pan=-0.35)
    # They start by taking turns, then finish each other's phrases, then speak at once.
    him.play("r:4 C4:1 E4:.5 G4:.5 A4:2 | r:12 | A4:1 B4:.5 C5:.5 B4:2 | r:4 | F4:1 A4:.5 C5:.5 D5:2 | r:4", 0, 0.34)
    her.play("r:12 E5:1 D5:.5 C5:.5 B4:2 | A4:1 C5:.5 D5:.5 E5:2 | r:4 | G5:1 E5:.5 D5:.5 E5:2 | r:4 | B4:1 D5:.5 E5:.5 G5:2", 0, 0.32)
    him.play("C5:1 B4:.5 A4:.5 G4:1 r:1 | A4:1 C5:.5 D5:.5 r:2 | F4:1 A4:.5 G4:.5 A4:1 r:1 | r:2 G4:1 D5:1 | E4:4 | r:4", 10, 0.36)
    her.play("r:2 C5:1 E5:1 | r:2 G5:1 E5:1 | r:3 A5:.5 G5:.5 | F5:1 D5:1 r:2 | C5:1 D5:.5 E5:.5 G5:2 | E5:4", 10, 0.34)
    him.play("A4:1 B4:.5 C5:.5 E4:2 | G4:1 A4:.5 B4:.5 G4:2 | F4:1 G4:.5 A4:.5 C5:2 | A4:3 r:1 | D4:1 F4:.5 A4:.5 D5:2 | C5:4 | B4:8?", 16, 0.36, dyn=[(0, 0.8), (24, 0.9), (32, 0.3)])
    her.play("C5:1 D5:.5 E5:.5 A5:2 | B4:1 C5:.5 D5:.5 E5:2 | D5:1 E5:.5 F5:.5 A5:2 | G5:1 E5:.5 D5:.5 C5:2 | F5:1 A5:.5 F5:.5 D5:2 | E5:4 | E5:8?", 16, 0.34, dyn=[(0, 0.8), (24, 0.9), (32, 0.3)])
    return c


def farewell() -> Cue:
    """Armour, and the long walk between two lines of silent men. The Word is their footstep."""
    c = Cue("farewell", 24, notes="0 the choice and the armour, 0.5 the lower city, 1 between the two lines.")
    c.layer("base", at=-23).layer("city", at=-20, **{"from": 0.5}).layer("line", at=-21, **{"from": 1.0})
    ch = " ".join([T.CHORALE_CHORDS, "Am:4 Fmaj7:4 Dm7:4 Em:4", T.CHORALE_CHORDS, "Fmaj7:4 C/E:4 Dm7:4 Em:4", T.CHORALE_HOME_CHORDS, "Fmaj7:4 G:4 Am:4 Esus4:4"])
    drum(c, "base", wet=-3, gain=-3).word(SKIN, 0, 24, vel=0.52)
    drum(c, "base", wet=0, gain=-8).word(BIG, 0, 24, every=2, vel=0.6)
    low(c, "base", ch, 0, 0.36, gain=-3, lo=28, hi=43)
    pad(c, "base", ch, 0, 0.26, insts=("cellos", "cellos"), ranges=((50, 60), (43, 52)), gain=-4, dark=0.3, dyn=[(0, 0.6), (32, 0.8), (64, 0.9), (92, 0.8), (96, 0.6)])
    for bar, home, insts in ((0, False, ("violas", "cellos", "bassoon")), (8, False, ("horn", "horn", "trombone")), (16, True, ("horn", "horn", "trombone"))):
        chorale(c, "city", bar, insts, home=home, vel=0.42, gain=-3, wet=-4, dyn=[(0, 0.6), (9, 1.0), (14, 0.8), (16, 0.4)])
    tr(c, "city", "violins", "vast", -5, -4).play("r:16 E5:2 C5:2 | A5:3 G5:1 | F5:1 E5:.5 D5:.5 C5:2 | B4:4 | r:16 | C6:1 B5:.5 A5:.5 G5:2 | E5:1 G5:.5 A5:.5 E5:2 | F5:1 E5:.5 D5:.5 F5:2 | E5:4", 0, 0.4,
                                                 dyn=[(0, 0.7), (24, 0.95), (56, 1.0), (64, 0.3)])
    tr(c, "city", "violins", "vast", -5, -4).play("A5:1 C6:.5 B5:.5 A5:2 | G5:1 A5:.5 B5:.5 D6:2 | C6:2 A5:2 | B5:4?", 20, 0.42, dyn=[(0, 0.8), (10, 1.0), (16, 0.4)])
    # Two thousand men who may not speak. They hum.
    a, t, b, bb = T.voices(ch, [(57, 67), (50, 60), (43, 53), (36, 46)])
    chorus(c, "line", ["", a, t, b], 0, "m", 0.62, gain=-3, wet=-2, dry=-3, counts=(0, 5, 10, 10))
    tr(c, "line", "tuba", "vast", -4, -7).play(T.bassline(ch, 33, 45), 0, 0.35)
    tr(c, "line", "trumpet_far", "vast", -1, -12).play(T.CHORALE_HOME, 16, 0.36, transpose=12, dyn=[(0, 0.6), (9, 1.0), (16, 0.3)])
    return c


def gate() -> Cue:
    """The Great Gate opens on the dark. Everything human is behind, and stops."""
    c = Cue("gate", 12, loop=False, tail=10, notes="Once, as the leaves begin to move. They stand open at bar 7 (21.6 s).")
    c.layer("base")
    ground(c, "base", "A1", gain=-9, partials=((0.5, 0), (1, 0), (2, -8), (3, -14)), swell=[(0, 0.4), (5.9, 1.0), (7, 0.8), (12, 0.5)])
    tr(c, "base", "organ_loud_ped", "vast", -4, -6).play("A1:24", 0, 0.5, attack=3.0, release=1.5, dyn=[(0, 0.3), (23.5, 1.0), (24.5, 0.0)])
    for inst, line, g in (("tuba", "r:4 A1:8 F1:4 G1:4 A1:4", -4), ("trombone", "r:4 E3:8 C3:4 D3:4 E3:4", -4), ("horn", "r:8 A3:4 A3:4 B3:4 B3:4", -3),
                          ("cellos_trem", "A2:8 E3:4 F3:4 G3:4 A3:4", -5), ("violas_trem", "r:8 C4:4 C4:4 D4:4 E4:4", -6), ("violins_trem", "r:12 A4:4 B4:4 E5:4", -6)):
        tr(c, "base", inst, "vast", -4, g).play(line, 0, 0.6, attack=0.5, dyn=[(0, 0.35), (12, 0.6), (23.5, 1.0), (24.3, 0.1), (25, 0)])
    chorus(c, "base", ["r:12 E4:4 G4:4 B4:4", "r:12 C4:4 D4:4 E4:4", "r:8 A3:4 A3:4 B3:4 B3:4", "r:8 A2:4 F2:4 G2:4 A2:4"], 0, "a", 0.8, gain=-3, wet=-2, dry=-4,
           swell=[(0, 0.4), (3, 0.6), (5.8, 1.0), (6.1, 0.2), (6.4, 0)])
    drum(c, "base", wet=-3, gain=0).word(BIG, 0, 6, vel=0.75).word(SKIN, 2, 4, vel=0.8)
    cymbal(c, "base", 6, 0, gain=-9)
    drum(c, "base", wet=-1, gain=-1).audio(hit("gong", 0, "hit_f.wav"), 6, -3).audio(hit("bdrum", 3, "v5"), 6, 0).audio(hit("ethnic", 1), 6, 0)
    # What is on the other side.
    weather(c, "base", "gong_scrape", 2, bar=6, bars=7, gain=-14, factor=18, hi=2600, seed=3)
    glint(c, "base", [(30, "E6", 0.6), (38, "B5", 0.5)], gain=-21, seconds=9)
    drum(c, "base", wet=1, gain=-8).word(BIG, 9, 1, vel=0.6)
    return c


def turn_back() -> Cue:
    """He turns round, and for the first time sees where he has lived."""
    c = Cue("turn_back", 12, loop=False, tail=10, notes="Once, when the Pyramid fills the view (ch2_040). It crests at bar 5 (14.4 s).")
    c.layer("base")
    ground(c, "base", "A1", gain=-14, swell=[(0, 0.2), (4, 0.9), (8, 0.9), (12, 0.2)])
    chorale(c, "base", 0, ("horn", "violas", "cellos"), vel=0.42, gain=-3, wet=-2, dyn=[(0, 0.5), (12, 0.9), (16, 0.8)])
    sung_chorale(c, "base", 4, home=True, vowel="a", dyn=0.75, gain=0, swell=[(0, 0.5), (2.2, 1.0), (3.6, 0.8), (4.4, 0.2)])
    chorale(c, "base", 4, ("violins", "violins", "violas"), home=True, vel=0.6, gain=-2, wet=-4, transpose=12, inner=((62, 74), (55, 65)), bass="bass",
            dyn=[(0, 0.7), (9, 1.0), (14, 0.8), (17, 0.2)])
    chorale(c, "base", 4, ("trumpet", "horn", "trombone"), home=True, vel=0.5, gain=-5, wet=-3, bass="tuba", dyn=[(0, 0.6), (9, 1.0), (14, 0.7), (17, 0.1)])
    tr(c, "base", "organ", "vast", -4, -8).play(" ".join(f"[{' '.join(v)}]:{b}" for v, b in ((("A2", "E3", "C4", "E4"), 1.5), (("D3", "A3", "D4", "F#4"), 0.5), (("F2", "C4", "F4", "A4"), 2),
                                                (("E2", "B3", "E4", "G4"), 1.5), (("F2", "C4", "F4", "A4"), 0.5), (("G2", "D4", "G4", "B4"), 2), (("F2", "C4", "E4", "A4"), 2), (("G2", "D4", "G4", "B4"), 2),
                                                (("A2", "E3", "A3", "E4", "A4"), 4))), 4, 0.4, legato=False)
    cymbal(c, "base", 4, 1, gain=-12)
    drum(c, "base", wet=-3, gain=-2).word(SKIN, 0, 4, vel=0.45).word(BIG, 4, 4, vel=0.75)
    # A murmur coming down from millions: goodbye and come back are the same sound.
    chorus(c, "base", ["E5:4 C5:4 B4:4 A4:4", "C5:4 A4:4 G4:4 E4:4", "", ""], 8, "u", 0.4, gain=-7, wet=1, dry=-9, swell=[(0, 0.6), (4, 0.1)])
    tr(c, "base", "harp", "vast", -2, -3).play("A2:1 E3:1 B3:1 E4:1 | r:4 | A2:1 E3:1 C4:1 B4:1", 8, 0.26)
    return c


CUES = [redoubt, nights, farewell, gate, turn_back]
