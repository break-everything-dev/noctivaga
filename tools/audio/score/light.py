"""Title, the Days of Light, fire-holes."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403

H = T.HALF


def title() -> Cue:
    """A black screen and one small light. The tune is begun three times and stops three times."""
    c = Cue("title", 24, notes="Title and main menu.")
    c.layer("land", at=-27).layer("song", at=-19)
    ground(c, "land", "A1", gain=-14, partials=((0.5, -12), (1, 0), (2, -7), (3, -15)))
    weather(c, "land", "gong_scrape", 1, gain=-17, factor=22, hi=3200, swell=[(0, 0.5), (8, 0.9), (16, 0.55), (24, 0.5)])
    weather(c, "land", "susp_scrape", 0, bar=9, bars=10, gain=-28, factor=20, lo=900, hi=9000)
    d = drum(c, "land", wet=-2, gain=-2)
    d.word(BIG, 0, 24, every=2, vel=0.62)
    d.word(SKIN, 12, 8, every=2, vel=0.4, gain=-4)
    glint(c, "land", [(2, "E6", 0.6), (30, "B5", 0.7), (58, "G5", 0.6), (82, "E6", 0.5)], gain=-22, seconds=9)

    h = tr(c, "song", "harp", wet=-7, gain=1)
    h.play("A2:1 E3:1 B3:1 C4:1 | r:4", 0, 0.34)
    h.play("[A2 E3]:1 B3:1 E4:2 | [F#2 D3]:1 A3:1 D4:2 | [A2 E3]:1 C4:1 F#4:2 | [G2 D3]:1 B3:1 D4:2", 4, 0.34)
    h.play(T.rolled("Fmaj7:4 C/E:4 D:4 G/B:4", (0, 2, 4, 5, 6, 5, 4, 2), 41, 74), 12, 0.36)
    h.play("[A2 E3]:1 B3:1 E4:2 | r:2 A3:1 D4:1 | r:4 | r:2 B3:1 E4:1", 20, 0.28)
    # First attempt: a horn, very far away. It stops where she stopped.
    tr(c, "song", "horn", wet=-1, gain=-5).play(T.bars(H), 4, 0.36, dyn=[(0, 0.7), (6, 1.0), (13, 0.8), (15, 0.15)])
    pad(c, "song", "Am9:8 Am:4 D/F#:2 Em7:2 Am:2 D:2 G:6", 2, 0.22, gain=-5, wet=-5, dyn=[(0, 0.25), (12, 0.8), (24, 0.9), (32, 0.3)])
    # Second: strings, an octave up, cut off on the crest.
    tr(c, "song", "violins", wet=-5, gain=-2).play(T.bars(H, 3, 4), 10, 0.42, transpose=12, dyn=[(0, 0.55), (3, 0.95), (5, 0.9), (6.4, 0.2)])
    tr(c, "song", "cellos", wet=-6, gain=-3).play("A2:2 D3:2 G2:4", 10, 0.42, dyn=[(0, 0.6), (4, 0.8), (8, 0.2)])
    # Third: the Millions, one breath. Their own three words are under it: E, E, F sharp, A.
    prog = "Fmaj7:4 C/E:4 D:4 G/B:4 Em7:4"
    a, t, b = T.voices(prog, [(57, 66), (50, 62), (41, 52)])
    chorus(c, "song", ["r:4 r:4 E4:1 E4:.5 F#4:.5 A4:2 G4:1 F#4:.5 E4:.5 D4:2 E4:4", a, t, b], 12, "o", 0.55, gain=-3, wet=-1, dry=-3,
           swell=[(0, 0.35), (2, 0.8), (3.5, 1.0), (4.6, 0.5), (5.2, 0.2)])
    pad(c, "song", prog, 12, 0.34, gain=-4, dyn=[(0, 0.5), (12, 1.0), (20, 0.3)])
    low(c, "song", prog, 12, 0.36, gain=-5)
    # What is left: one flute, trying again.
    tr(c, "song", "flute", wet=-4, gain=-5).play(f"r:2 {T.bars(H, 3)} G4:2?", 18, 0.35, transpose=12, dyn=[(0, 0.8), (6, 0.8), (8.5, 0.1)])
    return c


def prologue() -> Cue:
    """The only sunlight. Four ages of the same sixteen bars, crossfaded by how old the sun is."""
    c = Cue("prologue", 16, notes="Intensity is the age of the sun: 0 gold, 0.35 red, 0.7 ember, 1 out. Mirdath's hum is in the bars 1-4 and 9-12.")
    c.layer("hum", at=-21.5, ref=1.0, until=0.55, positional=True)
    c.layer("gold", at=-23, ref=1.0, until=0.1)
    c.layer("red", at=-22, ref=0.0, **{"from": 0.35, "until": 0.45})
    c.layer("ember", at=-24, ref=0.0, **{"from": 0.7, "until": 0.75})
    c.layer("out", at=-26, ref=0.0, **{"from": 1.0})

    hummed(c, "hum", 0, room="meadow", wet=-13, gain=0, who="mirdath")
    hummed(c, "hum", 8, room="meadow", wet=-13, gain=-1, who="mirdath", take=2)

    ch = f"{T.DAY_CHORDS} D:4 A/C#:4 Bm7:2 E:2 A:4 {T.DAY_CHORDS} F#m7:4 D:4 Em7:4 A:4"
    tr(c, "gold", "harp", "hall", -9, 0).play(T.rolled(ch, (0, 3, 4, 5, 6, 5, 4, 3), 45, 78), 0, 0.36)
    pad(c, "gold", ch, 0, 0.3, gain=-7, room="hall", wet=-6, dyn=[(0, 0.6), (16, 0.85), (32, 0.6), (48, 0.9), (64, 0.6)])
    low(c, "gold", ch, 0, 0.3, inst="bass_pizz", gain=-5, room="hall", wet=-9)
    # The flute answers when she stops, about something else, as a bird would.
    tr(c, "gold", "flute", "hall", -7, -4).play(
        "r:14 A5:1 B5:.5 C#6:.5 | A5:1.5 F#5:.5 E5:2 | C#5:1 E5:.5 F#5:.5 E5:2 | D5:1 F#5:.5 E5:.5 B4:2 | C#5:3 r:1 | r:14 E5:1 F#5:.5 A5:.5 |"
        " C#6:1.5 B5:.5 A5:2 | F#5:1 A5:.5 F#5:.5 E5:2 | G5:1 F#5:.5 E5:.5 D5:2 | E5:3 r:1", 0, 0.36, dyn=[(0, 0.8), (64, 0.8)])
    tr(c, "gold", "clarinet", "hall", -8, -8).play("r:16 F#4:4 E4:4 D4:2 G#4:2 E4:4 r:16 C#4:4 D4:4 B3:4 C#4:4", 0, 0.34)
    c.track("gold", "glock", pan=0.35, gain=-17, send={"hall": -4}).play("r:4 E6:2 B6:2 r:4 r:4 F#6:4 r:8 A6:4 r:8 E6:4 r:4 G6:4 r:4 C#7:4 r:4", 0, 0.3)

    # Red: under the same tune the thirds have fallen. The harp still tries.
    night = f"{T.NIGHT_CHORDS} F:4 C/E:4 Dm7:2 Esus4:2 Am:4 {T.NIGHT_CHORDS} Fmaj7:4 Dm7:4 Em7:4 Am:4"
    tr(c, "red", "harp", "hall", -5, -1).play(T.rolled(night, (0, 3, None, 5, None, 4, None, None), 45, 74), 0, 0.33)
    pad(c, "red", night, 0, 0.26, gain=-5, wet=-9, dark=0.4)
    low(c, "red", night, 0, 0.3, gain=-6)
    tr(c, "red", "oboe", "vast", -5, -9).play("r:16 C5:1.5 A4:.5 G4:2 | E4:1 G4:.5 A4:.5 G4:2 | F4:1 A4:.5 F4:.5 E4:2 | r:4 | r:16 | E4:1.5 C5:.5 B4:2 | A4:1 F4:.5 D4:.5 A4:2 | G4:4? | r:4", 0, 0.32)

    # Ember: low strings holding on, a bell of cooling metal.
    pad(c, "ember", "Am:8 Fmaj7:8 Dm:8 Esus4:8 Am:8 Fmaj7:8 Bdim:8 Am:8", 0, 0.2, insts=("violas", "cellos", "cellos"), ranges=((55, 65), (45, 57), (38, 48)), gain=-4,
        wet=-4, dark=0.7)
    ground(c, "ember", "A1", gain=-18)
    glint(c, "ember", [(6, "E6", 0.6), (24, "C6", 0.7), (42, "B5", 0.6), (56, "A5", 0.6)], gain=-19, seconds=8)
    tr(c, "ember", "harp", "vast", -2, -4).play("A2:4 r:8 E3:4 r:8 C3:4 r:8 B2:4 r:12 A2:4 r:8", 0, 0.25)

    # Out: the Night Land. Nearly nothing, and under it, for the first time, the beat.
    ground(c, "out", "A1", gain=-15, partials=((0.5, -10), (1, 0), (2, -8), (3, -17)))
    weather(c, "out", "gong_scrape", 2, gain=-21, factor=24, hi=2200)
    drum(c, "out", wet=0, gain=-7).word(BIG, 4, 12, every=4, vel=0.5)
    return c


def rest() -> Cue:
    """Fire-holes. Small, close, a coal's worth of warmth."""
    c = Cue("rest", 16, lufs=-22, notes="Sitting at a fire-hole.")
    c.layer("base", at=-23).layer("together", at=-27, ref=0.0, **{"from": 0.5})
    ch = "Am9:4 C:4 G/B:4 D/F#:4 Fmaj7:4 C/E:4 Dm7:4 Esus4:4 Am9:4 G/B:4 C:4 D:4 Fmaj7:4 Em7:4 Dm7:4 A5:4"
    pad(c, "base", ch, 0, 0.18, insts=("violas", "cellos", "cellos"), ranges=((55, 67), (48, 59), (40, 50)), gain=-2, room="hall", wet=-5, dark=0.4,
        dyn=[(0, 0.5), (16, 0.8), (32, 0.6), (48, 0.85), (64, 0.5)])
    tr(c, "base", "harp", "hall", -5, 1).play(T.rolled(ch, (0, None, 3, None, 4, None, 5, None), 40, 72), 0, 0.27)
    tr(c, "base", "clarinet", "hall", -4, -5).play("r:16 A4:1 C5:.5 D5:.5 C5:2 | G4:3 r:1 | F4:1 A4:.5 G4:.5 E4:2 | r:4 | r:16 | E4:1 G4:.5 A4:.5 B4:2 | G4:3 r:1 | F4:1 E4:.5 D4:.5 E4:2 | r:4", 0, 0.28)
    ground(c, "base", "A1", gain=-25)
    drum(c, "base", "hall", -4, -14).word(SKIN, 2, 14, every=4, vel=0.35)
    # With her: a second player answers the first.
    tr(c, "together", "violin", "hall", -5, -8).play("r:20 E5:1 D5:.5 C5:.5 B4:2 | r:4 | B4:1 A4:.5 G#4:.5 A4:2 | r:16 | r:4 | D5:1 C5:.5 B4:.5 C5:2 | r:4 | C5:1 B4:.5 A4:.5 A4:2", 0, 0.3)
    tr(c, "together", "bass_pizz", "hall", -8, -7).play(T.bassline(ch), 0, 0.3)
    return c


CUES = [title, prologue, rest]
