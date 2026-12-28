"""Orchestration shorthands shared by the cues."""

from __future__ import annotations

from functools import lru_cache

import numpy as np

from lib import choir, synth
from lib.core import SR, add, bandpass, curve, db, fade, highpass, lowpass, n, seeded, shelf, stereo
from lib.sampler import hit, hz, midi
from lib.score import BAR, BEAT, parse

from . import theme as T

# Seats on the stage: pan, and how much of the hall each one excites.
SEATS = {
    "violins": -0.42, "violins_trem": -0.42, "violins_pizz": -0.42, "violins_spic": -0.42, "violas": 0.18, "violas_trem": 0.18,
    "violas_spic": 0.18, "violas_pizz": 0.18, "cellos": 0.4, "cellos_trem": 0.4, "cellos_spic": 0.4, "cellos_pizz": 0.4,
    "bass": 0.12, "bass_nv": 0.12, "bass_trem": 0.12, "bass_pizz": 0.12, "bass_spic": 0.12, "violin": -0.2, "harp": -0.5,
    "flute": -0.1, "flute_nv": -0.1, "flute_exp": -0.1, "clarinet": 0.1, "oboe": 0.05, "bassoon": 0.2, "bassoon_nv": 0.2,
    "horn": -0.3, "horn_mute": -0.3, "horn_stac": -0.3, "trumpet": 0.3, "trumpet_vib": 0.3, "trumpet_far": 0.35, "trombone": 0.35,
    "trombone_stac": 0.35, "tuba": 0.25, "tuba_stac": 0.25, "organ": 0.0, "organ_ped": 0.0, "organ_loud": 0.0,
    "organ_loud_ped": 0.0, "glock": 0.3, "marimba": 0.2,
}

CHOIR_DB = -11.0
PAD_DB = 7.0  # held chords must carry the harmony, not only colour the bass
TEXTURE_DB = 16.0
BIG = (("ethnic", ""), ("ethnic_hand", "_p_"))
SKIN = (("bdrum", "v2"), ("bdrum", "v1"))
TIMP = (("timp", "Timpani2_Hit_v3"), ("timp", "Timpani2_Hit_v1"))
WOOD = (("logdrum", "slitdrum0"), ("logdrum", "slitdrum1"))


def tr(cue, stem, inst, room="vast", wet=-8.0, gain=0.0, **kw):
    kw.setdefault("pan", SEATS.get(inst, 0.0))
    return cue.track(stem, inst, gain=gain, send={room: wet}, **kw)


def pad(cue, stem, chords, bar=0, vel=0.3, insts=("violins", "violas", "cellos"), ranges=((62, 76), (55, 67), (48, 60)), gain=0.0, room="vast",
        wet=-8.0, dyn=None, attack=0.5, times=1, dark=0.0):
    lines = T.voices(chords, ranges)
    out = []
    for inst, line in zip(insts, lines):
        t = tr(cue, stem, inst, room, wet, gain + PAD_DB, dark=dark)
        t.play(line, bar, vel, attack=attack, release=0.9, times=times, dyn=dyn)
        out.append(t)
    return out


def low(cue, stem, chords, bar=0, vel=0.35, inst="bass", lo=28, hi=45, gain=0.0, room="vast", wet=-10.0, dyn=None, times=1, attack=0.3):
    return tr(cue, stem, inst, room, wet, gain).play(T.bassline(chords, lo, hi), bar, vel, attack=attack, release=0.9, dyn=dyn, times=times)


def sung(text, transpose=0.0, vowel="a", dyn=0.6, start=0.0):
    """Notation -> choir notes in seconds."""
    notes, _ = parse(text, transpose)
    out = []
    for at, beats, ps, acc, v in notes:
        out.append((start + at * BEAT, beats * BEAT * 0.985, ps[0], float(np.clip(dyn * (1 + 0.16 * acc), 0, 1)), v or vowel))
    return out


@lru_cache(maxsize=12)
def _sung(cue_id, stem, lines, vowel, dyn, counts, parts, seed, width, breath):
    """A choir singing the same verse with the same seed sounds the same, so sing it once."""
    total = max(parse(l)[1] for l in lines if l) * BEAT + 1.5
    out = np.zeros((n(total), 2), np.float32)
    spots = {"s": -0.35, "a": 0.3, "t": -0.15, "b": 0.2}
    for part, line, c in zip(parts, lines, counts):
        if line:
            out += choir.section(sung(line, vowel=vowel, dyn=dyn), part, c, total, vowel, width * 0.6, spots[part], seed=f"{cue_id}{stem}{part}{seed}", breath=breath)
    return out


def chorus(cue, stem, lines, bar=0, vowel="a", dyn=0.6, gain=0.0, room="vast", wet=-3.0, dry=0.0, counts=(8, 8, 7, 7), parts="satb", seed=0, width=0.95,
           swell=None, breath=0.02):
    """Four-part (or fewer) wordless choir. lines = notation, top part first."""
    out = _sung(cue.id, stem, tuple(lines), vowel, dyn, tuple(counts), parts, seed, width, breath)
    # Many singers add up; the orchestra is mixed around -30 dB, so the choir has to come to it.
    t = cue.track(stem, "choir", gain=dry, send={room: wet - dry})
    t.audio(out, bar, gain + CHOIR_DB)
    if swell:
        t.swell(*[(bar + b, v) for b, v in swell])
    return t


def solo_voice(cue, stem, line, bar=0, part="s", who=0, vowel="m", dyn=0.6, gain=0.0, room="vast", wet=-6.0, pan=0.0, transpose=0.0, breath=0.05, vibrato=0.7):
    x = choir.sing(sung(line, transpose, vowel, dyn), part, who, vowel, breath=breath, vibrato=vibrato, seed=f"{cue.id}{bar}", solo=True, glide=0.13)
    return cue.track(stem, "voice", gain=0.0, pan=pan, send={room: wet}).audio(x, bar, gain)


def drum(cue, stem, room="vast", wet=-5.0, gain=0.0, **kw):
    return cue.track(stem, "drum", gain=gain + 3, send={room: wet}, **kw)


@lru_cache(maxsize=32)
def _stretched(kind, pick, contains, seconds, factor, seed, tilt, lo, hi):
    x = synth.stretch(hit(kind, pick, contains), factor, seconds, seed=seed, tilt=tilt)
    x = bandpass(x, lo, hi, 1)
    return x / (np.abs(x).max() + 1e-9) * 0.5


def weather(cue, stem, kind="gong_scrape", pick=0, contains="", bar=0, bars=None, gain=-14.0, factor=14, tilt=0.0, lo=60, hi=7000, room="vast", wet=-6.0,
            swell=None, seed=0):
    """A struck or scraped metal sample slowed until it is a landscape."""
    bars = bars or cue.bars - bar
    x = fade(_stretched(kind, pick, contains, bars * BAR + 4.0, factor, seed, tilt, lo, hi), 4.0, 4.0)
    t = cue.track(stem, "weather", send={room: wet}).audio(x, bar, gain + TEXTURE_DB)
    if swell:
        t.swell(*swell)
    return t


def ground(cue, stem, note, bar=0, bars=None, gain=-14.0, swell=None, partials=((1, 0), (2, -10), (3, -20)), move=0.1):
    bars = bars or cue.bars - bar
    x = fade(synth.drone(hz(midi(note)), bars * BAR + 3.0, seed=cue.id, partials=partials, move=move), 3.0, 3.0)
    t = cue.track(stem, "drone").audio(x, bar, gain - 4)
    if swell:
        t.swell(*swell)
    return t


def glint(cue, stem, notes, bar=0, gain=-16.0, room="aether", wet=-4.0, seconds=7.0, bright=0.45, seed=0):
    """Bowed metal: notes = [(beat, note, level)]."""
    t = cue.track(stem, "glint", send={room: wet}, gain=-4)
    rng = seeded("glint", cue.id, stem, bar)
    for i, (beat, note, lev) in enumerate(notes):
        x = synth.bowed_metal(hz(midi(note)), seconds, seed=f"{cue.id}{i}{seed}", bright=bright, ratios=(1, 2.0, 2.76, 4.1, 5.4))
        k = len(x)
        e = np.sin(np.linspace(0, np.pi, k)) ** 1.3
        t.audio(x * e.astype(np.float32)[:, None] * db(-20 * (1 - lev)), bar, gain + TEXTURE_DB - 5, offset=beat * BEAT)
        t.pan = 0.0
    return t


def cymbal(cue, stem, bar, pick=0, gain=-14.0, room="vast", wet=-8.0, end=True):
    """Suspended-cymbal swell that peaks exactly on the bar line."""
    x = hit("susp_roll", pick)
    e = lowpass(np.abs(x).mean(axis=1), 6, 1)
    pk = int(np.argmax(e))
    return cue.track(stem, "cym", send={room: wet}).audio(x, bar, gain, offset=-pk / SR if end else 0.0)


def hummed(cue, stem, bar=0, who="naani", line=None, take=1, room="hall", wet=-8.0, gain=0.0, pan=0.0):
    """The tune, hummed by one of our own voices (see voice/hum.py). Until those are rendered the
    formant singer stands in, so that the score can always be built."""
    from lib.core import CACHE, load

    line = line or T.bars(T.HALF)
    f = CACHE / "hum" / f"{who}_{take}.wav"
    if f.exists():
        x = load(f)
    else:
        x = choir.sing(sung(line, vowel="m", dyn=0.62), "s", 0, "m", breath=0.05, vibrato=0.6, seed=f"{who}{take}", solo=True, glide=0.13)
    x = x / (np.abs(x).max() + 1e-9) * 0.13
    return cue.track(stem, "voice", pan=pan, send={room: wet}).audio(x, bar, gain)


def chorale(cue, stem, bar, insts, home=False, vel=0.4, gain=0.0, room="vast", wet=-6.0, dyn=None, transpose=0, inner=((52, 64), (45, 57)), bass=None):
    """The Redoubt's hymn. insts = (melody players, second, third)."""
    top, ch = (T.CHORALE_HOME, T.CHORALE_HOME_CHORDS) if home else (T.CHORALE, T.CHORALE_CHORDS)
    tr(cue, stem, insts[0], room, wet, gain).play(top, bar, vel, transpose=transpose, dyn=dyn)
    for inst, line in zip(insts[1:], T.voices(ch, inner)):
        tr(cue, stem, inst, room, wet, gain - 2).play(line, bar, vel * 0.9, dyn=dyn)
    if bass:
        tr(cue, stem, bass, room, wet, gain - 1).play(T.bassline(ch, 29, 43), bar, vel, dyn=dyn)


def sung_chorale(cue, stem, bar, home=False, vowel="o", dyn=0.6, gain=0.0, wet=-2.0, dry=-2.0, swell=None, counts=(9, 8, 8, 8), room="vast", seed=0, transpose=0):
    top, ch = (T.CHORALE_HOME, T.CHORALE_HOME_CHORDS) if home else (T.CHORALE, T.CHORALE_CHORDS)
    a, t, b = T.voices(ch, [(55, 65), (48, 58), (40, 51)])
    lines = [top, a, t, b]
    if transpose:
        lines = [" ".join(f"{T.names(int(midi(x.split(':')[0])) + transpose)}:{x.split(':')[1]}" if x[0] not in "r|" else x for x in l.split()) for l in lines]
    return chorus(cue, stem, lines, bar, vowel, dyn, gain, room, wet, dry, counts, swell=swell, seed=seed)
