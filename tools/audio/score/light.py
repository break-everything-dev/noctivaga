"""Title, the Days of Light, rest."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403

N, S = T.NIGHT, T.SUN


def title() -> Cue:
    """A black screen and one small light. The tune is begun three times and never finished."""
    c = Cue("title", 24, notes="Menu and title card. Loop.")
    c.layer("land", ref=1.0, fade_in=[0, 0]).layer("song", ref=1.0, fade_in=[0.0, 0.5])
    ground(c, "land", "D1", gain=-13, partials=((1, 0), (2, -5), (3, -15), (4, -20)))
    weather(c, "land", "gong_scrape", 1, gain=-17, factor=22, hi=3200, swell=[(0, 0.5), (8, 0.9), (16, 0.55), (24, 0.5)])
    weather(c, "land", "susp_scrape", 0, bar=9, bars=10, gain=-27, factor=20, lo=900, hi=9000)
    d = drum(c, "land", wet=-2, gain=-2)
    d.word(BIG, 0, 24, every=2, vel=0.62)
    d.word(SKIN, 12, 8, every=2, vel=0.4, gain=-4)
    glint(c, "land", [(2, "A5", 0.7), (30, "D6", 0.6), (58, "E5", 0.7), (82, "A5", 0.5)], gain=-22, seconds=9)

    h = tr(c, "song", "harp", wet=-7, gain=1)
    h.play("D3:1 A3:1 E4:1 F4:1 | r:4", 0, 0.34)
    h.play("[D3 A3]:1 E4:1 A4:2 | [C3 G3]:1 E4:1 G4:2 | [D3 A3]:1 F4:1 C5:2 | [F3 C4]:1 A4:1 C5:2", 4, 0.34)
    h.play(T.rolled("Bbmaj7:4 F/A:4 C/G:4 G:4", (0, 2, 4, 5, 6, 5, 4, 2), 45, 79), 12, 0.36)
    h.play("[A2 E3]:1 D4:1 E4:2 | r:2 A4:1 D5:1 | r:4 | r:2 E4:1 A4:1", 20, 0.28)
    # First attempt: a horn, very far away.
    tr(c, "song", "horn", wet=-1, gain=-5).play(T.bars(N, 1, 2), 4, 0.36, transpose=0, dyn=[(0, 0.7), (3, 1.0), (8, 0.55), (9, 0.4)])
    pad(c, "song", "Dm9:8 Am7:4 C:4 Dm:4 F:4 G:4 Dm:4", 2, 0.22, gain=-5, wet=-5, dyn=[(0, 0.25), (12, 0.8), (24, 0.95), (32, 0.4)])
    # Second: strings take it higher and are cut off on the crest.
    tr(c, "song", "violins", wet=-5, gain=-2).play(T.bars(N, 3, 4), 8, 0.42, transpose=12, dyn=[(0, 0.55), (5, 0.95), (7, 0.8), (8, 0.3)])
    tr(c, "song", "cellos", wet=-6, gain=-3).play("D3:2 A3:2 | Bb3:2 C4:2 | D4:4".replace(" | ", " "), 8, 0.42, dyn=[(0, 0.6), (8, 0.8), (12, 0.2)])
    # Third: the Millions, one breath.
    prog = "Bbmaj7:4 F/A:4 C/G:4 G:4 Asus4:4"
    top = T.bars(N, 5, 6)
    a, t, b = T.voices(prog, [(60, 69), (52, 64), (43, 55)])
    chorus(c, "song", ["A4:4 " + "F4:4 " + top, a, t, b], 12, "o", 0.55, gain=-3, wet=-1, dry=-3, swell=[(0, 0.35), (2, 0.8), (3.5, 1.0), (4.6, 0.5), (5.2, 0.2)])
    pad(c, "song", prog, 12, 0.34, gain=-4, dyn=[(0, 0.5), (12, 1.0), (20, 0.3)])
    low(c, "song", prog, 12, 0.36, gain=-5)
    # What is left: one flute, two notes of an answer that does not come.
    tr(c, "song", "flute", wet=-4, gain=-5).play("r:2 A4:1 G4:.5 E4:.5 F4:1 D4:1 E4:4?", 18, 0.35, dyn=[(0, 0.8), (6, 0.8), (10, 0.1)])
    return c


def prologue() -> Cue:
    """The only sunlight. Four ages of the same sixteen bars, crossfaded by how old the sun is."""
    c = Cue("prologue", 16, notes="Intensity = age of the sun: 0 gold, 0.33 red, 0.66 ember, 1 out. `hum` is Mirdath herself: play it at her position if possible.")
    c.layer("hum", ref=0.0, fade_out=[0.55, 0.85], positional=True)
    c.layer("gold", ref=1.0, fade_out=[0.12, 0.42])
    c.layer("red", ref=0.0, fade_in=[0.12, 0.4], fade_out=[0.5, 0.75])
    c.layer("ember", ref=0.0, fade_in=[0.45, 0.72], fade_out=[0.85, 1.0])
    c.layer("out", ref=0.0, fade_in=[0.7, 1.0])

    # She hums it to herself, a little free, and always stops at the same place.
    hum = f"{T.bars(S, 1, 2, 3)} D5:1.5 C5:.5 A4:2 r:4 {T.bars(S, 5, 6)} r:4 {T.bars(S, 1)} C5:1 B4:.5 A4:.5 G4:1 r:1 r:8 {T.bars(S, 7)} E4:3? r:1 r:4"
    solo_voice(c, "hum", hum, 0, "s", 0, "m", 0.62, gain=-4, room="meadow", wet=-12)

    ch = f"{T.SUN_CHORDS} D:4 G:2 A7sus4:2 D:4 Bm7:4 G:4 Em7:4 Asus4:4 D:4".replace("A7sus4", "A7sus4")
    h = tr(c, "gold", "harp", "hall", -9, 0)
    h.play(T.rolled(ch, (0, 3, 4, 5, 6, 5, 4, 3), 45, 79), 0, 0.36)
    pad(c, "gold", ch, 0, 0.3, gain=-7, room="hall", wet=-6, dyn=[(0, 0.6), (16, 0.85), (32, 0.7), (48, 0.9), (64, 0.6)])
    low(c, "gold", ch, 0, 0.3, inst="bass_pizz", gain=-5, room="hall", wet=-9)
    tr(c, "gold", "flute", "hall", -7, -5).play("r:4 r:4 A5:1.5 B5:.5 A5:2 r:4 E5:1 F#5:.5 G5:.5 E5:2 r:4 r:4 G5:1 F#5:.5 E5:.5 D5:2 A5:3 G5:1 F#5:1 E5:1 D5:2 r:4 r:4 B5:1.5 A5:.5 G5:2 r:4 r:4 A5:4?".replace("  ", " "), 0, 0.36,
                                                 dyn=[(0, 0.8), (64, 0.8)])
    tr(c, "gold", "clarinet", "hall", -8, -8).play("r:16 G4:2 F#4:2 G4:4 r:8 r:8 D4:4 G4:4 E4:4 D4:4 r:4", 0, 0.34)
    c.track("gold", "glock", pan=0.35, gain=-17, send={"hall": -4}).play("r:4 E6:2 G6:2 r:8 E6:1 D6:3 r:12 A6:4 r:8 F#6:4 r:8 E6:4 r:4", 0, 0.3)

    # Red: the thirds have fallen. The harp still tries.
    night = f"{T.NIGHT_CHORDS} Dm:4 Gm7:2 Asus4:2 Dm:4 Bbmaj7:4 Gm7:4 Em7:4 Asus4:4 Dm:4"
    tr(c, "red", "harp", "hall", -5, -1).play(T.rolled(night, (0, 3, None, 5, None, 4, None, None), 45, 76), 0, 0.33)
    pad(c, "red", night, 0, 0.26, gain=-5, room="vast", wet=-9, dark=0.4)
    low(c, "red", night, 0, 0.3, gain=-6)
    tr(c, "red", "violin", "vast", -5, -9).play(f"r:16 {T.bars(N, 5, 6)} r:8 r:8 r:8 {T.bars(N, 7)} E4:4? r:4", 0, 0.34)
    tr(c, "red", "oboe", "vast", -5, -10).play("r:4 r:4 A4:1.5 C5:.5 D5:2 C5:1 A4:3 r:16 r:4 F4:1 G4:.5 A4:.5 D4:2 r:4 r:4 G4:1 F4:.5 E4:.5 D4:2 r:12", 0, 0.32)

    # Ember: low strings holding on, a bell of cooling metal.
    pad(c, "ember", "Dm:8 Bbmaj7:8 Gm:8 Asus4:8 Dm:8 Bbmaj7:8 Em7:8 Dm:8", 0, 0.2, insts=("violas", "cellos", "cellos"), ranges=((55, 65), (45, 57), (38, 48)), gain=-4, wet=-4, dark=0.7)
    ground(c, "ember", "D1", gain=-17)
    glint(c, "ember", [(6, "A5", 0.6), (24, "F5", 0.7), (42, "E5", 0.6), (56, "D5", 0.6)], gain=-19, seconds=8)
    tr(c, "ember", "harp", "vast", -2, -4).play("D3:4 r:8 A3:4 r:8 F3:4 r:8 E3:4 r:12 D3:4 r:8", 0, 0.25)

    # Out: the Night Land. Nearly nothing, and under it, for the first time, the beat.
    ground(c, "out", "D1", gain=-15, partials=((1, 0), (2, -8), (3, -18)))
    weather(c, "out", "gong_scrape", 2, gain=-21, factor=24, hi=2200)
    drum(c, "out", wet=0, gain=-7).word(BIG, 4, 12, every=4, vel=0.5)
    return c


def rest() -> Cue:
    """Fire-holes. Small, close, a coal's worth of warmth."""
    c = Cue("rest", 16, lufs=-22, notes="Sitting at a fire-hole. Loop.")
    c.layer("warm", fade_in=[0, 0])
    ch = "Dm9:4 F:4 C:4 G:4 Bbmaj7:4 F/A:4 Gm7:4 Asus4:4 Dm9:4 C/E:4 F:4 G:4 Bbmaj7:4 Am7:4 Gm7:4 D5:4"
    pad(c, "warm", ch, 0, 0.18, insts=("violas", "cellos", "cellos"), ranges=((55, 67), (48, 59), (41, 50)), gain=-2, room="hall", wet=-5, dark=0.4,
        dyn=[(0, 0.5), (16, 0.8), (32, 0.6), (48, 0.85), (64, 0.5)])
    tr(c, "warm", "harp", "hall", -5, 1).play(T.rolled(ch, (0, None, 3, None, 4, None, 5, None), 41, 74), 0, 0.27)
    tr(c, "warm", "clarinet", "hall", -4, -5).play(f"r:16 {T.bars(N, 7)} E4:3? r:1 r:8 r:4 F4:1 G4:.5 A4:.5 C5:2 B4:3 r:1 r:4 A4:1 G4:.5 E4:.5 D4:2 r:4 r:4", 0, 0.28)
    ground(c, "warm", "D1", gain=-24)
    drum(c, "warm", "hall", -4, -14).word(SKIN, 2, 14, every=4, vel=0.35)
    return c


CUES = [title, prologue, rest]
