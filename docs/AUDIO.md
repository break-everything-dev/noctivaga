# Audio

What there is, how to ask for it, and how to make it again. The words are in `docs/STORY.md`; the call signatures are in `docs/ARCHITECTURE.md`.

## 1. Four ideas that everything follows

1. **One clock.** A bar is **3.6 s**, which is one figure of the Master-Word (beats at 0, 0.9, 1.35, 1.8 s). Every cue is written on that grid, so any cue can follow any other, and a beat in the world can fall on the music: `fposmod(Audio.music_time(), 3.6)` is the place in the bar.
2. **One key.** The heavy beat is an A, the light one an E above it, the Diskos hums on the same A. Everything is written around A. Do not pitch these sounds.
3. **The tune is the plot.** The first half (four bars, climbs, stops one step short) is all that anybody living knows. The House finishes it wrongly in `false_song`. The true second half is heard in `ending` and nowhere before.
4. **Silence is a cue.** Where section 3 says *nothing*, let there be nothing.

## 2. Playing it

- **Stems.** `Audio.intensity(x)` moves the stems of a cue as `data/audio/music.json` says. All stems of a cue have the same length to the sample and loop without a seam. A `positional` stem belongs to somebody: pass the node, `Audio.music(&"prologue", 3.0, mirdath)`.
- **Changing cues.** A looping cue enters at the place in the bar where the old one stands, so the beat never stumbles. One-shots (`"loop": false`) start at their beginning; if the game can wait for a bar line, better still.
- **Ducking** needs no code. Compressors on the `Music` and `Ambience` buses listen to `Voice` and `Aether` (side chain, in `data/audio/bus_layout.tres`): music falls by about 10 to 13 dB under speech and comes back in a second. A Silent One and her far heartbeat play on `Voice`, so the music makes way for them too.
- **Levels.** Music is mastered to -18 LUFS (quiet cues lower on purpose), voices to -19 LUFS, effects to a healthy peak with their place in the mix in `db` of `sfx.json`. Buses stay at 0 dB.

## 3. Cue sheet

`M` music, `A` ambience, `S` a sound played with `Audio.sfx`, `L` one started with `Audio.loop`. Numbers after a cue are the intensity.

### Everywhere
| Moment | Sound |
|---|---|
| Title and menus | M `title`; when the name appears S `title_struck` |
| Seated at a fire-hole | S `fire_sit`, M `rest` 0, with Naani `rest` 1; L `fire_hole` on every fire-hole |
| Being destroyed | S `destroyed`, music out in 0.4 s, then the teller's bark |
| A Silent One within 35 m | L `silent_near` on it and `Audio.hush` by distance; S `silent_turn` when it notices, S `silent_gone` when it has passed |
| Her answer to the Word | S `word_her_heavy`, `word_her_light` instead of the `aether_` pair; from very far, S `word_her_far` (the whole figure in one file) |
| False calls | Use the `aether_` pair beat by beat, or the whole figures S `word_hollow`, `word_stumbling`. They are the same drum on purpose: only the rhythm lies |

### Prologue
| Beat | Sound |
|---|---|
| `sunlight` | A `meadow`, M `prologue` 0 with Mirdath as `at`: she hums in bars 1 to 4 and 9 to 12, and stops |
| `red` to `out` | intensity follows the sun: 0 gold, 0.35 red, 0.7 ember, 1 out; A `dunes` from 0.7, 8 s |
| `gate` | S `gate_meadow` |
| `light` | *Nothing* for a bar, then S `light_on`, then the title |

### 1. The Last Redoubt
| Beat | Sound |
|---|---|
| `wake`, `greeting` | A `tower`, L `instruments`, M `redoubt` 0 |
| `glass_*` | M `redoubt` 1, L `spyglass_move` while it turns, S `spyglass_focus`, S `spyglass_found` |
| `laughter` | S `great_laughter`, from the east |
| `hush` | S `instruments_stop`, end L `instruments`, M off in 1.5 s, A off in 3 s. *Nothing* until she speaks |
| `answered` | M `nights` 0, after her first *Millions* |
| `night_two` to `night_twelve` | M `nights` 0.5. `night_nine`: S `hum_half` before `ch1_560`; it breaks off by itself |
| `cut_off` | M off, fade 0, on the instant the line ends. *Nothing* |
| `choice`, `compass`, `armour` | M `farewell` 0; S `diskos_wake` on *woke* |
| `great_gate` | A `gate_hall`; S `lights_out` after *Lights*; M `farewell` 0.5, then 1 between the two lines. S `gate_opens` and M `gate` in the same frame: both stand open at 21.6 s |

### 2. The Grey Dunes
| Beat | Sound |
|---|---|
| `circle` | L `circle_hum` along the light, S `circle_crossed`, S `gate_shuts` far behind |
| `turn_back` | A `crowd_far`, M `turn_back` when the Pyramid fills the view |
| After it | A `dunes`, M `circle`. `Audio.intensity` as the danger is: 0 alone, 0.35 uneasy, 0.7 hunted, 1 fighting |
| `road` | A `road` |
| `watcher_near` | A `watcher`, M `watcher`, intensity = the quiver of the ear; S `watcher_ear`, S `watcher_wake` |
| `thread` | M off in 4 s, then S `word_her_far` |

### 3. The House of Silence
| Beat | Sound |
|---|---|
| Arrival | A `house_country`, M `house` 1. **Intensity is how much sound is left** |
| `sound_leaves` | Let it fall: wind (0.8, with `Audio.hush` 0.4), footsteps (0.6), breath (0.4), his voice (0.2). At 0 only the beat is left: the true Word, in the base stem |
| `ch3_240` | M off, then M `false_song`. She sings the half we know, does not stop, and is home two bars too early (over at 21.6 s, gone by 30) |
| `sound_returns` | `hush` back to 0 in 3 s; S `word_her_far` |

### 4. The Slope and the Fountain
| Beat | Sound |
|---|---|
| `blind` | A `slope_wind`, M `slope` 0. From `companion` on `slope` 0.5: something keeps pace, on the left ear only. Never explain it |
| `glow` on | A `gorge`, L `gas_fire` on the small flames, M `gorge`; 1 while hunted |
| The Fountain | S `fountain_intake`, `fountain_leap`, `fountain_sink`. The cue breathes in four bars (14.4 s). To make flame and music one thing, run the rhythm from `Audio.music_time()`: leap at 0.0 of every 14.4 s, full at 0.7 to 7.5, sunk by 9.9, breath in from 13.1 |
| `sea` | A `dry_sea`, M `dry_sea`, steps on surface `shells` |

### 5. The Dark Pyramid
| Beat | Sound |
|---|---|
| Inside | A `lesser`, S `drip`, S `wreck` underfoot, M `lesser` 0; 0.5 at the wall, the drawing and the slate; 1 near the sleeper, with L `sleeper_breath` (one bar in, one bar out, in time with the cue) and S `sleeper_stirs` |
| `conduit` | M off; S `conduit_wakes` and M `windows` together: full at 1.8 s; S `conduit_dies` at 9 s |
| `found` | M `found` 0. Before `ch5_200` S `stone_word`, **her stone** (`stone_knock_heavy`, `stone_knock_light` for single beats) |
| `answer_right`, `name` | M `found` 0.5, then 1 from *There was a gate* |
| `good_night` | M off in 6 s before it begins. After *We are still here*, and not under it, M `good_night` |

### 6. The Homeward Way
| Beat | Sound |
|---|---|
| Walking | A `dunes`, M `homeward` 0, 0.5 while they talk, 1 in danger |
| `under_the_house` | A `house_country`, M `house` at 0.4 |
| `ch6_450` | `Speech` ends it dead. In the same frame M off with fade 0, A off with fade 0, `Audio.hush(1, 0.01)`. *Nothing.* No music until chapter 7 |
| `lifted` | L `heart_far` |

### 7. The Calling of the Millions
| Beat | Sound |
|---|---|
| `carry` | A `night_awake`, M `mile_dread` 0 |
| `laughter`, `ear` | S `great_laughter`, S `watcher_wake`; M `mile_dread` 0.5 |
| `seen` | M `mile_seen` |
| `hounds` | S `hound_pack`; M `mile_dread` 1 |
| `first_voice_*` | M off in 3 s. The voice, then S `one_fist` |
| `many_voices` | M `mile_many` 0 on the next bar; 0.35 with `ch7_150`, 0.7 with `ch7_160`, 1 with `ch7_170`. Start `ch7_170` on a bar line: its four syllables are the four beats |
| `guns`, `lights_out` | S `guns_wake` (7.2 s). M off in 2 s, S `lights_out`, A off |
| `in_the_dark` | *Nothing at all* under `ch7_260` |
| `fire` | S `guns_fire`, S `ears_ringing`; two bars later M `mile_guns` (1 while chased) |
| `army` | S `gate_opens`, L `army_march`, S `crowd_cheer`, M `mile_gate`. It has gone by 50 s |
| `told` | *Nothing* |

### Epilogue
| Beat | Sound |
|---|---|
| `valley`, `robe`, `places` | A `last_road` |
| `road_moves` | L `road_moves`, L `crowd_weep`, M `calling_song` 0, 0.5, 1 as the singing comes over the hills |
| `good_night` | M off in 6 s, loops off. The player's Word. Then *nothing* for at least 3.6 s |
| `knock` | S `stone_word_far` at her position: the same stone as in chapter 5. Rings at 0, 0.9, 1.35, 1.8 s |
| `run` | S `road_stops`, M `run` with `ch8_160` |
| `still_here` | M `still_here`, fade 1.5 |
| `fields` | A `fields`, M `fields`; both gone before `ch8_260` (4 s) |
| `the_gate` | S `gate_meadow`. After *I ran*, two seconds of nothing, then M `ending`: she hums alone, reaches the place where it stops at 10.8 s, and at 12.6 s goes on. Credits from 32.4 s |

## 4. The music

Two cues of the old plan are not there on purpose. There is no music for the moment when she is struck (`ch6_450`): it is the one place where the score itself is cut off. Her waking has two: `run`, which climbs and is not allowed to arrive, and `still_here`. The credits are the second half of `ending`.

One module per part of the journey in `tools/audio/score/`; the tune and its harmony are in `theme.py`. `data/audio/music.json` carries a note for each cue. The same three words, *we are still here*, are a chorale (E, E, F sharp, A in the rhythm of the Word): it is the Redoubt's hymn, the first thing sung in chapter 7, and in `ending` it turns out to fit under her tune.

`check.py score` fails if any cue but `ending` quotes the true second half.

## 5. The voices

Every voice was invented: VoxCPM2 made each from the written description in `tools/audio/voice/cast.json`. Nobody was copied. Mirdath, Naani and the False Voice are one voice with different directions; the hum is hers too, taken apart and put on the notes of the tune (`hum.py`).

Two engines share the work. ZONOS3 speaks every line in the invented voices: quick, exact, always the same person, but it only understands *how fast* and *how loud*. VoxCPM2 takes written directions and plays again the lines that need acting (`key` and `feel` in `directions.json`).

Each take is transcribed by a local Whisper, compared with the script and measured (pace, pitch, holes, clicks, likeness to the character); the best one wins. The channel then decides where it lives: `spoken` in a little of the chapter's room, `thought` close and dry, `aether` with light that arrives just before the words, `record` through an old instrument, `hail` across miles. The False Voice has no room, no breath and no processing that could make it sound wicked. `aether`, `hail` and False Voice files are stereo. Interrupted lines (`cut` in `directions.json`) end dead, room and all.

To change one line: `batch.py render ID` (add `--engine voxcpm2` for one that needs acting), then `batch.py choose ID`.

## 6. Making it again

```
pip install -r tools/audio/requirements.txt
python tools/audio/fetch.py CLIPS               # the CC0 field recordings
export NOCT_VSCO=<VSCO 2 CE> NOCT_CLIPS=CLIPS NOCT_LLAMA=<llama-server> NOCT_MODELS=<gguf folder>
python tools/audio/build.py music [cue ...]       # also: sfx [id or pre* ...], ambience [id ...]
python tools/audio/voice/design.py                # invent the cast, once
python tools/audio/voice/singers.py speak; python tools/audio/voice/singers.py measure; python tools/audio/voice/hum.py
python tools/audio/voice/batch.py render --minutes 15; python tools/audio/voice/batch.py choose
python tools/audio/voice/crowd.py speak; python tools/audio/voice/crowd.py build       # the Millions
python tools/audio/voice/efforts.py speak; python tools/audio/voice/efforts.py cut     # gasps and grunts
python tools/audio/check.py                       # everything that can be measured
python tools/audio/look.py OUT.png FILE ...       # look at it
```

After `crowd.py build` render the beds `crowd_far` and `crowd_hall` and the sound `crowd_far` again, after `efforts.py cut` the sounds `naani_*`, and after `singers.py measure` the music: they are made of those voices.

`engine.py` names the model files it expects. Two are smaller copies of the published ones, made to fit in memory: `VoxCPM2-Q4.gguf` is the Q8 file put through `llama-quantize` (Q4_K_M), and `mmproj-VoxCPM2-Q8.gguf` is the BF16 file with its two-dimensional weights stored as Q8. The published files work as well: change the names in `engine.py`.

If speech comes out as noise on an Intel processor with AMX, the fault is in llama.cpp: at commit 6a1e889 its AMX code goes wrong on batched matrices. Build with `-DGGML_NATIVE=OFF`, which leaves AMX out.

Every render is reproducible: all chance is seeded by name. Work files go to `build/audio` and are not kept in the repository.
