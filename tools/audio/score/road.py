"""The Last Road, and what is at the end of it."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403


def calling_song() -> Cue:
    """The Millions sing over the dead: one hill begins, the next answers, and the last is out of sight.
    The song is the Redoubt's own hymn turned upside down: it goes gently down where the hymn goes up."""
    c = Cue("calling_song", 32, lufs=-20, notes="0 the near hills only, 0.5 the valley, 1 everybody. Fade it out over 6 s before 'Good night, everybody' (ch8_100).")
    c.layer("base", at=-23).layer("valley", at=-21, **{"from": 0.5}).layer("all", at=-19, ref=0.9, **{"from": 1.0})
    # A (4 bars) falls, B (4 bars) tries to rise and falls again.
    a = "A4:1 A4:.5 G4:.5 E4:2 | G4:1 G4:.5 F4:.5 D4:2 | F4:1 F4:.5 E4:.5 C4:2 | E4:4"
    b = "C5:1 C5:.5 B4:.5 A4:2 | B4:1 B4:.5 A4:.5 G4:2 | A4:1 G4:.5 F4:.5 G4:2 | E4:4"
    ca = "Am:2 C/E:2 G:2 Dm:2 F:2 Am/C:2 Esus4:2 Em:2"
    cb = "Am:2 Fmaj7:2 G:2 Em:2 Dm7:2 G:2 C:2 Am:2"

    def hill(stem, bar, tune, ch, counts, gain, wet, dry, dyn, swell, seed, vowel="o"):
        al, t, bs = T.voices(ch, [(55, 65), (48, 58), (40, 51)])
        chorus(c, stem, [tune, al, t, bs], bar, vowel, dyn, gain, "vast", wet, dry, counts, swell=swell, seed=seed)

    phrase = [(0, 0.35), (1.5, 0.9), (3, 0.8), (4.2, 0.0)]
    # Near: a few voices, women first.
    hill("base", 0, a, ca, (6, 5, 0, 0), 0, -3, -2, 0.55, phrase, 1)
    hill("base", 8, b, cb, (6, 5, 4, 4), 0, -3, -2, 0.6, phrase, 2)
    hill("base", 16, a, ca, (6, 6, 5, 5), 0, -3, -2, 0.62, phrase, 3)
    hill("base", 24, b, cb, (6, 6, 5, 5), 0, -3, -2, 0.6, phrase, 4)
    # Far: the answer, always a hill away, arriving when the near one has fallen quiet.
    for bar, tune, ch, s in ((4, a, ca, 5), (12, b, cb, 6), (20, a, ca, 7), (28, b, cb, 8)):
        hill("base", bar, tune, ch, (7, 6, 6, 6), -9, 3, -14, 0.55, phrase, s, "u")
        hill("valley", bar, tune, ch, (10, 9, 10, 10), -3, 0, -6, 0.68, phrase, s + 10, "a")
    pad(c, "valley", f"{ca} {ca} {cb} {cb} {ca} {ca} {cb} {cb}", 0, 0.24, gain=-6, wet=-3, dyn=[(b * 4, 0.55 + 0.4 * (b % 8 == 6)) for b in range(33)])
    low(c, "valley", f"{ca} {ca} {cb} {cb} {ca} {ca} {cb} {cb}", 0, 0.3, gain=-6)
    for bar, tune, ch, s in ((0, a, ca, 31), (8, b, cb, 32), (16, a, ca, 33), (24, b, cb, 34)):
        hill("all", bar, tune, ch, (12, 12, 12, 12), -2, 1, -6, 0.75, phrase, s, "a")
        chorale_top = T.voices(ch, [(69, 81), (60, 71)])
        tr(c, "all", "violins", "vast", -4, -5).play(tune, bar, 0.42, transpose=12, dyn=[(0, 0.5), (6, 0.95), (13, 0.8), (16, 0.3)])
        tr(c, "all", "violas", "vast", -4, -7).play(chorale_top[1], bar, 0.36, dyn=[(0, 0.5), (6, 0.9), (16, 0.3)])
    tr(c, "all", "organ_ped", "vast", -4, -8).play(T.bassline(f"{ca} {ca} {cb} {cb} {ca} {ca} {cb} {cb}", 36, 48), 0, 0.4)
    drum(c, "all", wet=0, gain=-11).word(BIG, 0, 32, every=8, vel=0.5)
    return c


def run() -> Cue:
    """'Run!' It climbs and climbs and is not allowed to arrive: only she can finish it."""
    c = Cue("run", 8, notes="From 'Stop the Road!' (ch8_150) until he reaches her. Cut to `still_here` with a fade of 1.5 s.")
    c.layer("base")
    ch = "A:4 D/F#:4 G:4 Em7:4 A:4 D/F#:4 G:4 Esus4:4"
    tr(c, "base", "violins_spic", "vast", -9, 1).play(T.rolled(ch, (0, 1, 2, 3, 4, 3, 2, 1, 0, 1, 2, 3, 5, 4, 3, 2), 57, 86, 0.25), 0, 0.5)
    tr(c, "base", "violas_spic", "vast", -9, 0).play(T.rolled(ch, (1, 0, 1, 2, 1, 0, 1, 2), 55, 74, 0.25), 0, 0.46)
    tr(c, "base", "harp", "vast", -5, 0).play(T.rolled(ch, (0, 1, 2, 3, 4, 5, 6, 7), 45, 88, 0.25), 0, 0.42)
    pad(c, "base", ch, 0, 0.46, gain=-3, ranges=((69, 81), (57, 69), (48, 60)), dyn=[(0, 0.55), (15, 0.85), (16, 0.7), (32, 1.0)])
    low(c, "base", ch, 0, 0.5, gain=-2)
    tr(c, "base", "horn", "vast", -4, -2).play(f"{T.bars(T.HALF, 1, 2, 3)} G4:4 | {T.bars(T.HALF, 1, 3)} E4:1 F#4:.5 A4:.5 B4:2 | G4:1 F#4:.5 B4:.5 B4:2", 0, 0.56,
                                               dyn=[(0, 0.7), (16, 0.9), (32, 1.0)])
    a, t, b = T.voices(ch, [(64, 74), (55, 64), (45, 55)])
    chorus(c, "base", [T.voices(ch, [(71, 79)])[0], a, t, b], 0, "a", 0.8, gain=-3, wet=-1, dry=-4, swell=[(0, 0.5), (4, 0.8), (8, 1.0)])
    d = drum(c, "base", wet=-5, gain=-1)
    d.word(BIG, 0, 8, vel=0.75).word(SKIN, 0, 8, vel=0.7)
    for b_ in range(8):
        for t_ in (0.45, 2.25, 2.7, 3.15):
            d.audio(hit("tenor", b_, "_mp_"), b_, -12, offset=t_)
    return c


def still_here() -> Cue:
    """After the running: breath, and a harp, and hardly daring to."""
    c = Cue("still_here", 16, lufs=-23, notes="ch8_170 to ch8_210. Very low under the voices.")
    c.layer("base")
    ch = "D:4 A/C#:4 Bm7:4 G:4 D/F#:4 G:4 Em7:4 Asus4:4 D:4 A/C#:4 G:4 D/F#:4 Em7:4 Bm7:4 G:4 Asus4:4"
    pad(c, "base", ch, 0, 0.2, gain=-2, room="hall", wet=-4, dyn=[(0, 0.4), (32, 0.75), (64, 0.45)], ranges=((62, 74), (54, 66), (47, 58)))
    tr(c, "base", "harp", "hall", -5, 1).play(T.rolled(ch, (0, None, 2, None, 4, None, 3, None), 45, 74), 0, 0.26)
    chorus(c, "base", ["r:16 A4:4 B4:4 G4:4 E4:4 r:16 G4:4 F#4:4 G4:4 E4:4", "r:16 F#4:4 G4:4 E4:4 D4:4 r:16 E4:4 D4:4 D4:4 D4:4", "", ""], 0, "u", 0.4, gain=-7, room="vast", wet=0, dry=-8, counts=(8, 8, 0, 0))
    # Their own three words, once, from the clarinet.
    tr(c, "base", "clarinet", "hall", -4, -5).play("r:32 E4:1 E4:.5 F#4:.5 A4:2 | A4:4", 0, 0.3)
    low(c, "base", ch, 0, 0.24, gain=-8, room="hall")
    return c


def fields() -> Cue:
    """The Underground Fields. The music of the first summer, played by people who have only read about it."""
    c = Cue("fields", 24, lufs=-20, notes="ch8_220 to the gate. It must be gone before 'You're late.' (ch8_260): fade 4 s.")
    c.layer("base")
    ch = "A:4 D/F#:4 Em7:4 A/C#:4 D:4 A/C#:4 Bm7:4 E:4 A:4 G:4 D/F#:4 A:4 F#m7:4 D:4 Em7:4 A:4 D:4 E/G#:4 F#m7:4 D:4 Bm7:4 A/C#:4 G:4 Esus4:4"
    tr(c, "base", "harp", "hall", -8, 1).play(T.rolled(ch, (0, 3, 4, 5, 6, 5, 4, 3), 45, 78), 0, 0.36)
    pad(c, "base", ch, 0, 0.3, gain=-4, room="hall", wet=-6, dyn=[(0, 0.55), (28, 0.85), (32, 0.65), (60, 0.95), (64, 0.7), (88, 1.0), (96, 0.5)])
    tr(c, "base", "bass_pizz", "hall", -8, -2).play(T.bassline(ch), 0, 0.34)
    tr(c, "base", "flute", "hall", -7, -3).play("r:12 A5:1 B5:.5 C#6:.5 A5:2 | F#5:1.5 A5:.5 B5:2 | A5:1 F#5:.5 E5:.5 C#5:2 | D5:1 F#5:.5 A5:.5 F#5:2 | E5:4 | r:16 |"
                                                " C#6:1.5 B5:.5 A5:2 | F#5:1 A5:.5 F#5:.5 D5:2 | G5:1 F#5:.5 E5:.5 B5:2 | A5:4 | r:16 | D5:1 F#5:.5 A5:.5 B5:2 | A5:1 E5:.5 F#5:.5 A5:2 | G5:1 B5:.5 A5:.5 G5:2 | E5:4", 0, 0.36)
    tr(c, "base", "oboe", "hall", -7, -7).play("r:32 C#5:1.5 D5:.5 E5:2 | D5:1 B4:.5 A4:.5 G4:2 | F#4:1 A4:.5 D5:.5 F#5:2 | E5:4 | r:16 | F#5:1.5 E5:.5 D5:2 | E5:1 B4:.5 C#5:.5 E5:2 | C#5:1 A4:.5 B4:.5 C#5:2 | D5:4 | r:16", 0, 0.32)
    tr(c, "base", "clarinet", "hall", -8, -7).play("A4:4 F#4:4 G4:4 E4:4 F#4:4 E4:4 D4:4 G#4:4 E4:4 D4:4 D4:4 C#4:4 C#4:4 F#4:4 G4:4 E4:4 A4:4 G#4:4 A4:4 F#4:4 B4:4 A4:4 B4:4 B4:4", 0, 0.3)
    c.track("base", "glock", pan=0.35, gain=-17, send={"hall": -4}).play("r:4 F#6:4 r:8 A6:4 r:12 E6:2 A6:2 r:12 C#7:4 r:8 A6:4 r:4 B6:4 r:12 E6:4 r:8", 0, 0.28)
    return c


def ending() -> Cue:
    """'I ran.' She turns round, and the tune goes on past the place where it stops. Then everybody plays it."""
    c = Cue("ending", 52, loop=False, tail=10, lufs=-17, notes="Once, on the silence after 'I ran' (ch8_270). She is alone to 10.8 s; at 16.2 s she passes the place where it stops. Credits from bar 9 (32.4 s). 197 s with the last ring.")
    c.layer("base")
    whole = f"{T.bars(T.HALF, 1, 2, 3)} {T.bars(T.TRUE)}"  # eight bars
    chords = "A:4 D/F#:2 Em7:2 A/C#:2 D:2 " + T.TRUE_CHORDS
    hummed(c, "base", 0, who="whole", line=whole, room="meadow", wet=-13, gain=1)

    # 1. Alone. Nothing joins her until she takes the step (bar 4, beat 3). Then one harp, as if by accident.
    tr(c, "base", "harp", "hall", -7, 0).play("r:14 A2:.5 E3:.5 A3:.5 C#4:.5 | " + T.rolled("G:2 A:2 D:2 F#m:2 D:2 E:2 A:4", (0, 2, 3, 4), 43, 74), 0, 0.3)
    pad(c, "base", "A:2 G:2 A:2 D:2 F#m:2 D:2 E:2 A:4", 3.5, 0.24, gain=-5, room="hall", wet=-5, dyn=[(0, 0.0), (2, 0.4), (14, 0.85), (18, 0.6)], ranges=((61, 73), (52, 64), (45, 57)))

    # 2. Strings and harp (bars 8 to 15): the tune, whole, plain.
    tr(c, "base", "violins", "hall", -5, 0).play(whole, 8, 0.44, transpose=12, dyn=[(0, 0.65), (12, 0.8), (14, 0.95), (28, 1.0), (32, 0.7)])
    pad(c, "base", chords, 8, 0.34, gain=-4, insts=("violas", "cellos"), ranges=((57, 69), (48, 60)), room="hall", wet=-5, dyn=[(0, 0.6), (28, 0.95), (32, 0.7)])
    tr(c, "base", "harp", "hall", -7, 0).play(T.rolled(chords, (0, 2, 3, 4), 43, 76), 8, 0.36)
    low(c, "base", chords, 8, 0.34, gain=-4, room="hall")

    # 3. Everyone who has carried a piece of it (bars 16 to 23): horn, clarinet and violin in turn, over the Word.
    tr(c, "base", "horn", "hall", -4, -2).play(f"{T.bars(T.HALF, 1, 2)}", 16, 0.46)
    tr(c, "base", "clarinet", "hall", -5, -2).play(f"{T.bars(T.HALF, 3)} {T.TRUE[0]}", 18, 0.46)
    tr(c, "base", "violin", "hall", -5, -2).play(T.bars(T.TRUE, 2, 3, 4, 5), 20, 0.48, transpose=12)
    tr(c, "base", "cellos", "hall", -5, -1).play("C#3:4 D3:2 B2:2 E3:2 F#3:2 D3:2 E3:2 D3:2 C#3:2 A2:2 C#3:2 F#3:2 G#3:2 A3:4", 16, 0.42)
    tr(c, "base", "flute", "hall", -6, -4).play("r:2 E5:1 A5:1 | F#5:2 G5:2 | E5:1 A5:.5 B5:.5 C#6:2 | B5:2 A5:2 | r:4 | A5:1 F#5:.5 A5:.5 C#6:2 | D6:2 B5:2 | C#6:4", 16, 0.36)
    pad(c, "base", chords, 16, 0.32, gain=-5, room="hall", wet=-5, ranges=((61, 73), (54, 66), (45, 57)), dyn=[(0, 0.6), (30, 0.95), (32, 0.7)])
    tr(c, "base", "harp", "hall", -7, 0).play(T.rolled(chords, (0, 3, 4, 5, 6, 5, 4, 3), 45, 79), 16, 0.36)
    low(c, "base", chords, 16, 0.36, gain=-4, room="hall", inst="bass_pizz")
    d = drum(c, "base", "hall", -4, -7)
    d.word(SKIN, 16, 8, vel=0.5)

    # 4. The hymn and the tune turn out to fit (bars 24 to 31): the city sings its three words beneath hers.
    hymn = T.voices("A:4 D:2 Em7:2 A:2 D:2 G:2 A:2 G:2 A:2 D:2 F#m:2 D:2 E:2 A:4", [(57, 66), (50, 60), (40, 52)])
    chorus(c, "base", ["E4:1 E4:.5 F#4:.5 A4:2 | F#4:1 F#4:.5 A4:.5 B4:2 | E4:1 E4:.5 A4:.5 A4:2 | B4:2 C#5:2 | B4:1 B4:.5 A4:.5 C#5:2 | D5:1 A4:.5 C#5:.5 C#5:2 | D5:2 E5:2 | C#5:4", *hymn],
           24, "a", 0.75, gain=-1, room="vast", wet=-3, dry=-3, counts=(12, 11, 11, 12), swell=[(0, 0.6), (3.5, 0.85), (6.8, 1.0), (8.2, 0.5)])
    tr(c, "base", "violins", "vast", -7, 1).play(whole, 24, 0.56, transpose=12, dyn=[(0, 0.8), (14, 1.0), (28, 1.0), (32, 0.7)])
    tr(c, "base", "violas", "vast", -8, -2).play(whole, 24, 0.5)
    chorale_low = T.voices(chords, [(52, 64), (45, 57)])
    for inst, line in zip(("horn", "trombone"), chorale_low):
        tr(c, "base", inst, "vast", -6, -4).play(line, 24, 0.48, dyn=[(0, 0.7), (28, 1.0), (32, 0.6)])
    low(c, "base", chords, 24, 0.5, gain=-2)
    tr(c, "base", "tuba", "vast", -6, -5).play(T.bassline(chords, 33, 45), 24, 0.45)
    drum(c, "base", wet=-4, gain=-2).word(BIG, 24, 8, vel=0.75).word(SKIN, 24, 8, vel=0.6)
    cymbal(c, "base", 24, 0, gain=-15)
    cymbal(c, "base", 27.5, 1, gain=-13)

    # 5. A long way down from there (bars 32 to 43): harp and strings, walking home. New ground, the same step.
    ch5 = "D:4 A/C#:4 Bm7:4 F#m7:4 G:4 D/F#:4 Em7:4 E:4 A:4 F#m7:4 D:4 E:4"
    tr(c, "base", "harp", "hall", -7, 0).play(T.rolled(ch5, (0, 3, 4, 5, 6, 5, 4, 3), 45, 78), 32, 0.34)
    pad(c, "base", ch5, 32, 0.3, gain=-3, room="hall", wet=-5, dyn=[(0, 0.7), (28, 0.9), (48, 0.55)])
    low(c, "base", ch5, 32, 0.32, gain=-4, room="hall", inst="bass_pizz")
    tr(c, "base", "cellos", "hall", -5, 0).play("F#3:1 A3:.5 B3:.5 D4:2 | C#4:1 E4:.5 D4:.5 A3:2 | B3:1 D4:.5 E4:.5 F#4:2 | E4:4 | G3:1 B3:.5 D4:.5 E4:2 | D4:1 A3:.5 B3:.5 F#3:2 | G3:1 B3:.5 A3:.5 G3:2 | G#3:4 |"
                                                " C#4:1 B3:.5 A3:.5 E4:2 | C#4:1 A3:.5 G#3:.5 F#3:2 | F#3:1 A3:.5 D4:.5 D4:2 | B3:4", 32, 0.4)
    tr(c, "base", "oboe", "hall", -5, -6).play("r:12 r:2 E5:1 C#5:1 | D5:4 | r:12 | r:2 E5:1 G#5:1 | A5:3 E5:1 | C#5:4 | D5:1 F#5:.5 A5:.5 F#5:2 | E5:4", 32, 0.32)

    # 6. She hums the end of it once more, to herself, and this time he is humming too.
    last = f"{T.HALF[2]} {T.bars(T.TRUE)}"
    hummed(c, "base", 44, who="last", line=last, room="hall", wet=-10, gain=0, pan=-0.12)
    hummed(c, "base", 44, who="his", line=" ".join(f"{T.names(int(midi(x.split(':')[0])) - 12)}:{x.split(':')[1]}" for x in last.split()), room="hall", wet=-10, gain=-3, pan=0.15)
    lch = "A/C#:2 D:2 " + T.TRUE_CHORDS
    tr(c, "base", "harp", "hall", -6, 0).play(T.rolled(lch.rsplit(" ", 1)[0], (0, 2, 3, 4), 43, 74) + " [A2 E3 A3 C#4]:1 E4:1 A4:2 | r:4 | [A2 E3]:4", 44, 0.28)
    pad(c, "base", lch, 44, 0.22, gain=-5, room="hall", wet=-4, dyn=[(0, 0.4), (16, 0.75), (24, 0.5), (27, 0.0)], ranges=((61, 73), (52, 64), (45, 57)))
    # The last thing in the game is the Word: four small beats, from close by.
    drum(c, "base", "hall", -8, -10).word(SKIN, 50, 1, vel=0.5)
    return c


CUES = [calling_song, run, still_here, fields, ending]
