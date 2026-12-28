"""The Night Land: the dunes, the Watcher, the House."""

from __future__ import annotations

from lib.score import Cue

from . import theme as T
from .kit import *  # noqa: F403


def ostinato(ch, cell, low, high, unit=0.5):
    return T.rolled(ch, cell, low, high, unit)


def circle() -> Cue:
    """Four depths of the same dark: alone, walking, hunted, fighting."""
    c = Cue("circle", 32, notes="0 alone, 0.35 something is near, 0.7 it is looking for you, 1 fighting.")
    c.layer("base", at=-27, ref=1.0).layer("walk", at=-25, ref=1.0, **{"from": 0.35}).layer("hunt", at=-21, ref=0.8, **{"from": 0.7}).layer("fight", at=-18.5, ref=0.7, **{"from": 1.0})
    eight = "Am:8 F/A:4 Am:4 Dm/A:8 Esus4:4 Am:4"
    alt = "Fmaj7:8 Dm7:4 Em:4 Bb/A:4 F/A:4 Esus4:8"
    ch = f"{eight} {eight} {alt} {eight}"
    # Alone.
    ground(c, "base", "A1", gain=-15, partials=((0.5, -11), (1, 0), (2, -11), (3, -19)))
    weather(c, "base", "gong_scrape", 0, gain=-17, factor=30, hi=2600, swell=[(0, 0.6), (9, 0.95), (17, 0.5), (26, 0.9), (32, 0.6)])
    drum(c, "base", wet=0, gain=-6).word(BIG, 0, 32, every=8, vel=0.55)
    glint(c, "base", [(14, "E6", 0.5), (45, "A5", 0.6), (78, "B5", 0.5), (110, "F5", 0.6)], gain=-23, seconds=9)
    tr(c, "base", "harp", "vast", -2, -3).play("r:12 A2:1 E3:1 B3:2 | r:16 | C4:1 B3:1 E3:2 | r:20 | F2:1 C3:1 G3:1 A3:1 | r:12 | A2:1 E3:1 B3:1 D4:1 | r:16 | B2:1 E3:1 A3:2 | r:16", 0, 0.24)
    tr(c, "base", "bassoon", "vast", -1, -8).play("r:32 E3:3 D3:1 | C3:4 | r:24 | r:8 F3:3 E3:1 | B2:4 | r:16", 0, 0.28)
    # Walking. The bass has the rhythm of the Word and nobody remarks on it.
    tr(c, "walk", "bass_pizz", "vast", -7, 0).play("A1:1 A1:.5 E2:.5 A1:2 | r:4", 0, 0.42, times=16)
    pad(c, "walk", ch, 0, 0.24, insts=("violas", "cellos", "cellos"), ranges=((52, 64), (45, 57), (38, 48)), gain=-3, dark=0.4, dyn=[(0, 0.6), (28, 0.8), (64, 0.7), (92, 0.95), (100, 0.7), (128, 0.6)])
    tr(c, "walk", "horn_mute", "vast", -2, -7).play("r:16 " + T.LAND + " | r:12 | A3:3 G3:5 | F3:3 E3:5 | r:16 | " + T.LAND + " | r:12", 0, 0.34)
    drum(c, "walk", wet=-3, gain=-8).word(SKIN, 1, 31, every=2, vel=0.4)
    # Hunted.
    tr(c, "hunt", "cellos_spic", "vast", -9, 1).play(ostinato(ch, (1, 1, 2, 1, 3, 2, 1, 2), 45, 60), 0, 0.44)
    tr(c, "hunt", "bass_spic", "vast", -9, 0).play(ostinato(ch, (0, None, None, 0, 0, None, None, None), 33, 48), 0, 0.5)
    pad(c, "hunt", ch, 0, 0.34, insts=("violins_trem", "violas_trem"), ranges=((69, 81), (57, 69)), gain=-7, wet=-6, dyn=[(b * 4, 0.45 if b % 8 < 6 else 0.95) for b in range(33)])
    drum(c, "hunt", wet=-4, gain=-4).word(TIMP, 0, 32, every=1, vel=0.5)
    tr(c, "hunt", "trombone", "vast", -4, -6).play("r:24 E3:3 F3:1 | E3:4 | r:24 | D3:3 Bb2:1 | E3:4 | r:24 | F3:3 Bb3:1 | A3:4 | r:24 | E3:3 F3:1 | E3:4".replace("Bb2", "A#2").replace("Bb3", "A#3"), 0, 0.5)
    # Fighting. The Word is in every hand; the light beat is the one that cuts.
    d = drum(c, "fight", wet=-6, gain=0)
    d.word(BIG, 0, 32, vel=0.8).word(SKIN, 0, 32, vel=0.75).word((("tenor", "_f_"), ("tenor", "_mf_")), 0, 32, vel=0.6, gain=-5)
    fill = [0.45, 2.25, 2.7, 2.925, 3.15]
    for b in range(32):
        for k, t in enumerate(fill if b % 4 == 3 else fill[:1] + fill[2:3]):
            d.audio(hit("ethnic_stick", b + k), b, -13, offset=t)
    tr(c, "fight", "trombone_stac", "vast", -7, 0).play(" | ".join("[A2 E3]:.5 r:.5 r:.5 A2:.5 [A2 E3]:1 r:1" if b % 4 != 3 else "[F2 C3]:.5 r:.5 [F2 C3]:.5 G2:.5 [E2 B2]:1 r:1" for b in range(32)), 0, 0.6)
    tr(c, "fight", "horn_stac", "vast", -5, -2).play(" | ".join("r:4" if b % 2 else "r:1.5 E4:.5 A4:1 r:1" for b in range(32)), 0, 0.62)
    tr(c, "fight", "violins_spic", "vast", -8, 0).play(T.rolled(ch, (3, 2, 3, 4, 3, 2, 3, 1, 3, 2, 3, 4, 5, 4, 3, 2), 57, 81, 0.25), 0, 0.5)
    cymbal(c, "fight", 16, 0, gain=-15)
    cymbal(c, "fight", 31, 2, gain=-15)
    return c


def watcher() -> Cue:
    """Beneath the Watcher of the North-East. Nothing worth hearing."""
    c = Cue("watcher", 16, lufs=-23, notes="Intensity is the quiver of the ear.")
    c.layer("base", at=-26).layer("ear", at=-25, **{"from": 0.5}).layer("quiver", at=-21, ref=0.7, **{"from": 1.0})
    ground(c, "base", "A1", gain=-8, partials=((0.5, 0), (1, -2), (1.0595, -14), (2, -16)), move=0.06)
    tr(c, "base", "organ_ped", "vast", 0, -10).play("A2:24 G#2:8 A2:32", 0, 0.3, attack=4.0, release=4.0)
    weather(c, "base", "gong_scrape", 3, gain=-19, factor=34, hi=1500, seed=4)
    glint(c, "ear", [(0, "A5", 0.6), (9, "A#5", 0.6), (20, "E6", 0.5), (31, "D#6", 0.6), (42, "A5", 0.7), (52, "A#5", 0.6)], gain=-15, seconds=11, bright=0.6)
    tr(c, "ear", "violin", "vast", -3, -12).play("A6:16 G#6:16 A6:16 A#6:16", 0, 0.2, attack=3.0, release=2.0, dyn=[(b * 4, 0.35 + 0.6 * (b % 4 == 2)) for b in range(17)])
    tr(c, "ear", "bass_nv", "vast", -5, -4).play("A1:14 r:2 G#1:14 r:2 A1:14 r:2 E1:14 r:2", 0, 0.3, attack=2.0)
    tr(c, "quiver", "violins_trem", "vast", -5, -6).play("[A5 A#5]:16 [E5 F5 A5]:16 [A5 A#5]:16 [G#5 A5 C6]:16", 0, 0.35, legato=False, attack=1.5)
    tr(c, "quiver", "cellos_trem", "vast", -5, -5).play("[A2 E3]:16 [G#2 D3]:16 [A2 E3]:16 [A#2 E3]:16", 0, 0.4, legato=False, attack=1.5)
    d = drum(c, "quiver", wet=-4, gain=-5)
    d.word(BIG, 0, 16, vel=0.55)
    for b in range(16):
        for t in (0.45, 2.25, 2.7, 3.15):
            d.audio(hit("bdrum", b, "v1"), b, -12, offset=t)
    return c


def house() -> Cue:
    """The House of Silence. The kindest music in the game, and it loses its players one by one."""
    c = Cue("house", 16, lufs=-20, notes="Intensity is how much sound is left: start at 1 and let it fall to 0 as the House takes the wind, the footsteps, the voice. At 0 only the beat remains.")
    c.layer("base", at=-29)
    for i, (name, at) in enumerate((("bass", -29), ("harp", -26), ("strings", -25), ("voices", -27), ("winds", -24))):
        c.layer(name, at=at, **{"from": round(0.2 * (i + 1), 2)})
    ch = "C:4 Am7:4 Fmaj7:4 G:4 C/E:4 Fmaj7:4 Dm7:4 G:4 Am7:4 Em7:4 Fmaj7:4 C/E:4 Dm7:4 G:4 C:8"
    # Under all of it, small and plain, somebody is telling the truth.
    drum(c, "base", wet=-4, gain=-9).word(SKIN, 0, 16, vel=0.42)
    tr(c, "bass", "bass_pizz", "hall", -6, -1).play(T.bassline(ch), 0, 0.33)
    tr(c, "bass", "cellos", "hall", -6, -6).play(T.voices(ch, [(48, 58)])[0], 0, 0.24, attack=0.6)
    tr(c, "harp", "harp", "hall", -6, 1).play(T.rolled(ch, (0, 2, 4, 2, 3, 2, 4, 2), 48, 76), 0, 0.3)
    pad(c, "strings", ch, 0, 0.28, insts=("violins", "violas"), ranges=((67, 77), (57, 67)), gain=-2, room="hall", wet=-5, dyn=[(0, 0.6), (24, 0.9), (32, 0.7), (48, 0.95), (64, 0.6)])
    s, a = T.voices(ch, [(67, 76), (60, 69)])
    chorus(c, "voices", [s, a, "", ""], 0, "u", 0.5, gain=-3, room="hall", wet=-1, dry=-4, counts=(8, 8, 0, 0))
    tune = ("r:4 E5:1.5 D5:.5 C5:2 | A4:1 C5:.5 D5:.5 E5:2 | D5:4 | r:4 | A5:1.5 G5:.5 E5:2 | F5:1 E5:.5 D5:.5 C5:2 | B4:4 |"
            " C5:1.5 D5:.5 E5:2 | G5:1 E5:.5 D5:.5 B4:2 | A4:1 C5:.5 E5:.5 G5:2 | E5:4 | F5:1.5 E5:.5 D5:2 | G5:1 F5:.5 D5:.5 E5:2 | C5:6 r:2")
    tr(c, "winds", "flute", "hall", -5, -3).play(tune, 0, 0.34, dyn=[(0, 0.7), (24, 0.95), (64, 0.7)])
    tr(c, "winds", "clarinet", "hall", -6, -5).play("r:4 C5:1.5 B4:.5 A4:2 | F4:1 A4:.5 B4:.5 C5:2 | B4:4 | G4:4 | C5:1.5 B4:.5 C5:2 | D5:1 C5:.5 B4:.5 A4:2 | G4:4 |"
                                                    " A4:1.5 B4:.5 C5:2 | E5:1 C5:.5 B4:.5 G4:2 | F4:1 A4:.5 C5:.5 E5:2 | C5:4 | A4:1.5 C5:.5 A4:2 | D5:1 D5:.5 B4:.5 C5:2 | G4:6 r:2", 0, 0.3)
    c.track("winds", "glock", pan=0.35, gain=-18, send={"hall": -3}).play("G5:4 E6:4 C6:4 D6:4 G5:4 C6:4 A5:4 B5:4 E6:4 G5:4 C6:4 G5:4 A5:4 D6:4 E6:8", 0, 0.28)
    return c


def house_song() -> Cue:
    """'I've finished your song for you.' It does not stop where she always stopped."""
    c = Cue("house_song", 9, loop=False, tail=4, lufs=-20, notes="Once, on ch3_240, with everything else silent. The half tune is heard at 0 s, the false ending at 14.4 s, over at 21.6 s.")
    c.layer("base")
    top = T.bars(T.HALF, 1, 2, 3) + " G4:4 " + T.bars(T.FALSE)
    hummed(c, "base", 0, who="false", line=top, room="hall", wet=-24, gain=0)
    # Then she sings with herself: a third, and a sixth, exactly together. No one breathes.
    hummed(c, "base", 3, who="falsethird", line="r:2 B4:2 B4:1 A4:.5 G#4:.5 E4:2 F#4:1 E4:.5 D4:.5 C#4:2", room="hall", wet=-20, gain=-6, pan=0.35)
    hummed(c, "base", 3, who="falsesixth", line="r:2 D4:2 D4:1 C#4:.5 B3:.5 A3:2 F#3:1 A3:.5 G#3:.5 E3:2", room="hall", wet=-20, gain=-7, pan=-0.35)
    end = "Gmaj7:1 F#m7:1 Amaj7/C#:2 Dmaj7:1 E7:1 Amaj9:6"
    pad(c, "base", end, 4, 0.22, gain=-9, room="hall", wet=-2, ranges=((69, 81), (61, 71), (52, 62)), dyn=[(0, 0.0), (2, 0.8), (7, 0.9), (12, 0.2)], attack=1.0)
    tr(c, "base", "harp", "hall", -3, -5).play("r:4 r:2 A3:.25 C#4:.25 E4:.25 G#4:.25 B4:.25 C#5:.25 E5:.5 G#5:1", 4, 0.25)
    c.track("base", "glock", gain=-22, send={"hall": -2}).play("r:4 r:3 G#6:1 | C#7:4", 4, 0.25)
    return c


CUES = [circle, watcher, house, house_song]
