# Audio

What there is, how to ask for it, and how to make it again. The words are in `docs/STORY.md`; the call signatures are in `docs/ARCHITECTURE.md`.

## 1. Four ideas that everything follows

1. **One clock.** A bar is **3.6 s**, which is one figure of the Master-Word (beats at 0, 0.9, 1.35, 1.8 s). Every cue is written on that grid, so any cue can follow any other, and a beat in the world can fall on the music: `fposmod(Audio.music_time(), 3.6)` is the place in the bar.
2. **One key.** The heavy beat is an A, the light one an E above it, the Diskos hums on the same A. Everything is written around A. Do not pitch these sounds.
3. **The tune is the plot.** The first half (four bars, climbs, stops one step short) is all that anybody living knows. The House finishes it wrongly in `house_song`. The true second half is heard in `ending` and nowhere before.
4. **Silence is a cue.** Where section 3 says *nothing*, let there be nothing.

## 2. Playing it

- **Stems.** `data/audio/music.json` lists the layers of a cue. `from`: the stem is fully in at this intensity (it arrives over the quarter below). `until`: it is fully in up to this intensity and gone a quarter later. All stems of a cue have the same length to the sample and loop without a seam, except those with `"loop": false`.
- **Changing cues.** Start the new deck at the old deck's place in the bar, `play(fposmod(old.get_playback_position(), 3.6))`, so that the beat never stumbles in a crossfade. One-shots (`"loop": false`) start at 0, on the next bar line if the game can wait.
- **Ducking.** While somebody speaks, lower `Music` by 7 dB and `Ambience` by 4 dB (0.25 s down, 0.8 s back). The cues leave room for this: with it, voices stay at least 9 dB clear between 300 Hz and 4 kHz.
- **Levels.** Music is mastered to -18 LUFS (quiet cues lower on purpose), voices to -19 LUFS, effects to a healthy peak with their place in the mix in `db` of `sfx.json`. Buses stay at 0 dB.
