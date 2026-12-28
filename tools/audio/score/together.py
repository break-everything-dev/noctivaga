"""Finding her, and the way home with her."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403


def found() -> Cue:
    """A stone in her hand, and then a name. The clarinet and the violin of the nights, in one room at last."""
    c = Cue("found", 24, lufs=-21, notes="0 the stone in her hand, 0.5 'You walked here?', 1 from 'There was a gate'.")
    c.layer("base", at=-25).layer("heart", at=-23, **{"from": 0.5}).layer("gate", at=-23, **{"from": 1.0})
    ch = "Am9:8 Fmaj7:4 Em7:4 Dm7:4 Am/C:4 Bdim:4 Esus4:4 Fmaj7:4 C/E:4 Dm7:4 Am7:4 Fmaj7:4 G:4 A5:8 D/F#:4 A/C#:4 Bm7:4 G:4 D:4 A/C#:4 Bm7:4 Em7:4"
    pad(c, "base", ch, 0, 0.2, gain=-2, room="hollow", wet=-8, dark=0.3, dyn=[(0, 0.35), (24, 0.7), (32, 0.5), (56, 0.8), (72, 0.75), (92, 0.7), (96, 0.35)], ranges=((60, 72), (54, 64), (45, 57)))
    low(c, "base", ch, 0, 0.24, gain=-7, room="hollow")
    him = tr(c, "heart", "clarinet", "hall", -7, -4, pan=0.2)
    her = tr(c, "heart", "violin", "hall", -7, -5, pan=-0.2)
    her.play("r:4 E5:3 D5:1 | C5:2 A4:2 | B4:4 | r:8 | D5:1 C5:.5 B4:.5 F5:2 | E5:4 | C5:1 E5:.5 G5:.5 A5:2 | G5:1 E5:.5 D5:.5 E5:2 | F5:3 E5:1 | C5:4 | r:4 | r:2 D5:1 G5:1 | E5:4 | r:4", 0, 0.34)
    him.play("r:16 A3:1 D4:.5 F4:.5 A4:2 | G4:1 E4:.5 D4:.5 C4:2 | r:8 | A4:3 C5:1 | B4:1 C5:.5 B4:.5 G4:2 | A4:1 C5:.5 A4:.5 F4:2 | E4:4 | A4:1 C5:.5 D5:.5 E5:2 | D5:4 | E4:4 | r:4", 0, 0.36)
    # A gate, that used to stick: the harp of the first summer, from very far off, and the light third with it.
    day = "D/F#:4 A/C#:4 Bm7:4 G:4 D:4 A/C#:4 Bm7:4 Em7:4"
    tr(c, "gate", "harp", "hall", -5, 1).play("A2:1 E3:1 B3:1 E4:1 r:4 " * 8 + T.rolled(day, (0, 3, 4, 5, 6, 5, 4, 3), 45, 78), 0, 0.3)
    him2 = tr(c, "gate", "cellos", "hall", -6, -4)
    him2.play("r:32 F3:4 G3:4 F3:4 E3:4 A3:4 B3:4 A3:8 " + "A3:4 E3:4 F#3:4 D3:4 F#3:4 E3:4 D3:4 E3:4", 0, 0.34)
    tr(c, "gate", "flute", "hall", -5, -6).play("r:64 F#5:1.5 E5:.5 D5:2 | C#5:1 E5:.5 F#5:.5 E5:2 | D5:1 F#5:.5 A5:.5 B5:2 | A5:4 | F#5:1 A5:.5 F#5:.5 E5:2 | C#5:4 | D5:1 E5:.5 F#5:.5 A5:2 | G5:4?", 0, 0.32)
    return c


def good_night() -> Cue:
    """To a mile of dark windows. The Redoubt's hymn, for one viola and one bassoon."""
    c = Cue("good_night", 9, loop=False, tail=9, lufs=-23, notes="Once, after 'We are still here' (ch5_380) has been said. Not under it.")
    c.layer("base")
    chorale(c, "base", 0, ("violas", "cellos", "bassoon"), vel=0.3, gain=0, room="hollow", wet=-3, dyn=[(0, 0.6), (9, 0.8), (16, 0.5)])
    chorale(c, "base", 4, ("horn", "violas", "cellos"), home=True, vel=0.28, gain=-2, room="hollow", wet=-2, dyn=[(0, 0.6), (9, 0.85), (13, 0.7), (18, 0.2)])
    tr(c, "base", "harp", "hollow", -4, -3).play("r:32 A2:1 E3:1 B3:2", 0, 0.26)
    ground(c, "base", "A1", gain=-22)
    return c


def homeward() -> Cue:
    """The Homeward Way. It walks, for the first time, like two people."""
    c = Cue("homeward", 32, notes="0 walking, 0.5 talking (the duet), 1 danger close. Everything stops dead with ch6_450: Audio.music(&\"\", 0).")
    c.layer("base", at=-23).layer("duet", at=-21, **{"from": 0.5, "until": 0.75}).layer("danger", at=-20, ref=0.5, **{"from": 1.0})
    a = "Am7:4 D/F#:4 G:4 C/E:4 Am7:4 Fmaj7:4 G:4 Em7:4"
    b = "Fmaj7:4 G:4 Am7:4 D:4 Fmaj7:4 C/E:4 Dm7:4 G:4"
    d_ = "C:4 G/B:4 Am7:4 Em7:4 Fmaj7:4 C/E:4 D/F#:4 G:4"
    ch = f"{a} {b} {d_} {b}"
    # Two sets of footsteps: his on the Word, hers a little quicker, and funnier.
    his = tr(c, "base", "bass_pizz", "hall", -8, 0)
    his.play(" ".join(f"{T.bassline(x + ':1').split(':')[0]}:1.5 {T.bassline(x + ':1').split(':')[0]}:.5 {T.bassline(x + ':1').split(':')[0]}:2" for x in [y.split(":")[0] for y in ch.split()]), 0, 0.36)
    tr(c, "base", "violas_pizz", "hall", -8, -3).play(T.rolled(ch, (None, 2, None, 3, 1, None, 4, 3), 53, 72), 0, 0.34)
    tr(c, "base", "harp", "hall", -7, -1).play(T.rolled(ch, (0, None, 3, None, None, 5, None, 4), 45, 74), 0, 0.28)
    pad(c, "base", ch, 0, 0.2, gain=-6, room="hall", wet=-5, dyn=[(0, 0.5), (32, 0.8), (64, 0.6), (96, 0.9), (128, 0.5)])
    drum(c, "base", "hall", -4, -11).word(SKIN, 0, 32, every=2, vel=0.4)
    # She has half a tune and so has he. They pass it to and fro; it always stops at the gate.
    her = tr(c, "duet", "violin", "hall", -7, -4, pan=-0.3)
    him = tr(c, "duet", "cellos", "hall", -8, -2, pan=0.3)
    her.play(f"{T.bars(T.HALF, 1, 2)} | r:8", 0, 0.38, transpose=12)
    him.play(f"r:8 {T.bars(T.HALF, 3)} G4:3 r:1 | E3:4 | F3:4 | G3:1 A3:.5 B3:.5 D4:2 | B3:4", 0, 0.4)
    her.play("E5:1 G5:.5 E5:.5 C5:2 | A4:1 C5:.5 D5:.5 E5:2 | D5:4 | r:4", 4, 0.36)
    her.play("A5:1 G5:.5 E5:.5 F5:2 | D5:1 E5:.5 G5:.5 B5:2 | C6:1.5 B5:.5 A5:2 | F#5:4 | A5:1 C6:.5 A5:.5 G5:2 | E5:1 D5:.5 C5:.5 G5:2 | F5:1 E5:.5 D5:.5 A5:2 | G5:4", 8, 0.4)
    him.play("C4:1 B3:.5 A3:.5 C4:2 | B3:1 A3:.5 B3:.5 D4:2 | E4:1 D4:.5 C4:.5 E4:2 | D4:4 | C4:1 A3:.5 C4:.5 E4:2 | G3:1 B3:.5 C4:.5 E4:2 | D4:1 C4:.5 A3:.5 F3:2 | G3:4", 8, 0.42)
    him.play(f"r:8 {T.bars(T.HALF, 1, 2)} | A3:4 | G3:4 | F#3:1 A3:.5 C4:.5 D4:2 | B3:4", 16, 0.4)
    her.play(f"G5:1 E5:.5 D5:.5 E5:2 | D5:1 C5:.5 B4:.5 G4:2 | r:8 | C5:1 E5:.5 G5:.5 A5:2 | G5:1 E5:.5 D5:.5 C5:2 | D5:4 | r:4", 16, 0.36)
    both = f"{T.bars(T.HALF, 1, 2, 3)} G4:3 r:1"
    her.play(both, 24, 0.42, transpose=12)
    him.play("C4:2 A3:2 | B3:2 G3:2 | C4:2 E4:2 | F#3:1 A3:.5 C4:.5 D4:2 | A3:2 C4:2 | G3:2 E3:2 | F3:2 A3:2 | B3:4", 24, 0.4)
    her.play("E5:1 A5:.5 G5:.5 E5:2 | C5:1 E5:.5 D5:.5 G4:2 | A4:1 C5:.5 D5:.5 F5:2 | D5:4", 28, 0.36)
    tr(c, "danger", "cellos_trem", "vast", -6, -4).play("[A2 E3]:8 [A2 F3]:8 [G2 D3]:8 [A2 E3]:8 [F2 C3]:8 [A2 E3]:8 [F2 D3]:8 [G2 D3]:8 " * 2, 0, 0.4, legato=False)
    tr(c, "danger", "bass_spic", "vast", -8, 0).play(ostin(ch), 0, 0.46)
    drum(c, "danger", wet=-4, gain=-3).word(BIG, 0, 32, vel=0.6).word(TIMP, 0, 32, every=2, vel=0.5)
    return c


def ostin(ch):
    return T.rolled(ch, (0, None, None, 0, 0, None, 0, None), 33, 47)


CUES = [found, good_night, homeward]
