# Architecture

Engine: **Godot 4.7.2**, GDScript with static types everywhere, Forward+ renderer, Jolt physics. This document is the contract between the parts of the game. If you need to change a contract, change it here in the same commit.

## 1. Layout

```
src/autoload/    singletons (few, small, listed below)
src/core/        engine-agnostic helpers: state machine, damage, senses, noise, light field, sequence director
src/player/      player body, states, camera rig, Diskos, Night-Hearing
src/creatures/   one folder per creature; shared brain pieces in creatures/common
src/companion/   Naani
src/world/       terrain, region building, scatter, fire-holes, sky, Watchers, House, monuments
src/fx/          shaders and particle scenes
src/chapters/    one folder per chapter: scene, script, layout data
src/ui/          HUD, menus, theme, subtitles, records
data/            JSON and .tres that designers edit without touching code
assets/          generated or imported media; every file is traceable through CREDITS.md
tools/           offline pipelines (Python, Blender, capture, QA). Nothing in the game depends on them at run time
tests/           unit and scene tests, headless
```

Rules: a folder may use `core` and `autoload` freely; `creatures`, `companion`, `player`, `world` never import from `chapters` or `ui`; `ui` listens to `Events` and never reaches into game objects. Scenes own their children; signals go up, calls go down.

## 2. Conventions

- 1 unit = 1 m. Y up, bodies face **-Z**. Imported models face +Z (glTF front), so every character scene holds the model under a `Model` node turned 180 degrees about Y.
- Files `snake_case`, classes `PascalCase`, signals in the past tense, private members `_underscored`. One class per file. Tabs. `gdformat` and `gdlint` must pass.
- Every tunable number lives in an exported `Resource` under `data/tuning/`, not in code.
- No string node paths across scenes; use groups, exports or unique names.
- Player-facing text comes from `data/`, never from code.
- Comments explain *why*. Public functions have a `##` doc comment.

### Collision layers
| # | Name | # | Name |
|---|---|---|---|
| 1 | world | 5 | thrown |
| 2 | player | 6 | hurtbox |
| 3 | creature | 7 | hitbox |
| 4 | companion | 8 | trigger |
| | | 9 | interactable |

### Input actions
`move_forward/back/left/right`, `look_up/down/left/right`, `sprint`, `crouch`, `dodge`, `strike`, `spin`, `listen`, `call`, `throw`, `interact`, `hand`, `frame` (look at landmark), `guide`, `pause`, `records`, `skip`.

### Audio buses
`Master` with children `Music`, `Ambience`, `SFX`, `Creatures`, `Voice`, `Aether`, `UI`. `World` groups Ambience+SFX+Creatures so that one fader can hush the world.

### Groups
`player`, `companion`, `creature`, `light_source`, `checkpoint`, `landmark`, `autopath`, `aether_source`.

## 3. Autoloads

| Name | Owns | Main API |
|---|---|---|
| `Events` | Signals only, no state | see 3.1 |
| `Settings` | User options, applied live, saved to `user://settings.cfg` | `get_value(key)`, `set_value(key, value)`, `changed(key, value)`, `reset()`, `describe()` (every key, type, range, text: the options menu and the command line are both built from it) |
| `SaveGame` | One progress file plus chapter unlocks, `user://progress.json`, versioned, written atomically | `write(checkpoint)`, `load()`, `has_progress()`, `unlock_record(id)`, `wipe()` |
| `Audio` | Everything that makes sound except voice | `sfx(id, at=null)`, `loop(id, node) -> handle`, `music(cue, fade)`, `intensity(x)`, `ambience(id, fade)`, `hush(amount, time)`, `listening(on)` |
| `Speech` | Voice lines, subtitles, captions, queueing | `await say(line_id, at=null)`, `bark(set_id, at)`, `stop()`, `caption(text_id, at)` |
| `Game` | Chapter flow, pausing, difficulty, retries, command line | `start_new()`, `resume()`, `goto_chapter(id, checkpoint)`, `finish_chapter()`, `destroyed(cause)`, `difficulty` |

### 3.1 Events
```
noise_made(at: Vector3, radius: float, source: Node)      # radius: how far a normal ear hears it
word_sent(at: Vector3, true_word: bool, source: Node)
aether_call(at: Vector3, kind: StringName, source: Node)  # &"true" &"mute" &"hollow" &"stumbling"
player_ready(player), player_hurt(amount, source), player_destroyed(cause)
diskos_changed(charge, spinning), listening_changed(active), dread_changed(amount)
awareness_changed(creature, state), checkpoint_reached(id), objective_changed(text_id)
speech_started(line), speech_finished(id), captioned(text, at)
record_unlocked(id), chapter_started(id), chapter_finished(id), landmark_seen(id)
```

## 4. Core services

- **`LightField`** (static): `exposure_at(point) -> float` 0 dark to 1 fully lit. Sums members of group `light_source` (`LightSource3D`: `radius`, `strength`, optional flicker) with one occlusion ray each, cached for 0.1 s. This is the truth for stealth and is independent of rendering quality.
- **`Senses`** (component): sight (range, angle, uses exposure and stance) and hearing (listens to `noise_made`), fills an awareness meter, emits state changes. All creatures share it, tuned by a `SensesProfile` resource.
- **`Health`, `Hurtbox`, `Hitbox`, `DamageInfo`**: damage only ever travels Hitbox -> Hurtbox -> Health.
- **`StateMachine` / `State`**: nodes, one state per script, `enter(msg)`, `exit()`, `tick(delta)`, `physics_tick(delta)`.
- **`Sequence`**: cutscene director used by chapter scripts as plain awaited code: `await seq.say("ch3_010")`, `await seq.shot(camera_marker, seconds)`, `await seq.walk(actor, marker)`, `seq.wait(t)`, `seq.play(actor, anim)`. Handles letterbox, control locks, pausing and hold-to-skip: when skipped, every await returns at once and `seq.finish()` puts everything where it would have ended.

## 5. Player API
```
class_name Player extends CharacterBody3D
lock(reason) / unlock(reason)           # controls; counted, never boolean
exposure() -> float; noise_radius() -> float; stance; is_listening()
diskos: Diskos                          # charge, spinning, spin(on), strike(), roar(), refill()
carry(node) / put_down()                # last_mile
take_hand(companion) / drop_hand()
set_dread(x); set_pull(direction, strength)
walk_to(point, speed) -> awaitable      # for sequences
head_look(target or null)
```

## 6. Chapters
Every chapter scene root extends `Chapter`:
```
@export var chapter_id: StringName
func begin(checkpoint: StringName)      # place the player, start music and ambience, run the opening
func _checkpoint(id)                    # save and restore exactly this state
signal finished
```
Checkpoints are `Checkpoint` nodes (fire-holes are one kind). Each chapter has an `AutoPath` (a chain of `AutoPoint` markers from start to finish with optional actions: `crouch`, `spin`, `wait_dark`, `interact`, `throw`, `word`). It powers **both** the player's `guide` pulse and the QA autopilot, so it can never quietly go out of date.

Terrain and placement are baked by the region builder (`docs/WORLD.md`) from a small text layout per region, into ordinary scenes that open and edit in the Godot editor.

## 7. Speech data
`data/script/<chapter>.json`: a list of
```
{ "id": "ch3_010", "speaker": "naani", "channel": "aether", "text": "subtitle text",
  "say": "optional respelling for the voice", "feel": "tender, urgent", "source": "ch. IV", "after": 0.4 }
```
`channel`: `spoken`, `thought` (narration), `aether` (mind-speech), `record`, `hail` (vast voice). Optional fields:

| Field | Meaning |
|---|---|
| `beat` | Which moment of the chapter the line belongs to. Lines of a beat play in file order. A beat named `glass_*` waits for its landmark. |
| `when` | A condition the chapter must answer before choosing the line, e.g. `youth_saved`. The list is in `docs/STORY.md`. |
| `prompt` | Key in `ui.json` to show beside the line, when the line teaches something. |
| `silent` | Show the subtitle but make no sound at all, even if audio exists (the House takes his voice). |
| `echoes` | Id of an earlier line that this one repeats on purpose. Record both with the same reading in mind. |
| `set` | Barks only: the set that `Speech.bark()` picks from. Sets named `talk_*` are exchanges: play them once, in order. |

`data/script/barks.json` has the same shape. `data/script/ui.json` is one flat object, dotted key to text; `{listen}` and other action names in braces are replaced by the bound key or button (`{move}` and `{look}` stand for four actions each). `data/codex/records.json` lists the Records. `python3 tools/story/validate_script.py --stats` checks all of it.

Audio is `assets/audio/voice/<id>.ogg`. **If the audio is missing the line still runs** at reading speed, so nobody waits for anybody.

## 8. Command line (everything the menus can do)
After `--`: `--chapter=ID`, `--checkpoint=ID`, `--set key=value` (repeatable, any key in `Settings.describe()`), `--list-settings`, `--reset-settings`, `--wipe-progress`, `--autoplay`, `--autoplay-speed=N`, `--shots=FILE --out=DIR`, `--version`, `--help`.

## 9. Performance budget
60 fps at 1080p: **Low** on integrated graphics, **High** on a mid-range card. Per view: 2 M triangles, 2500 draw calls, 6 shadowed lights, 1 directional at most; video memory under 1.5 GB on High. Presets Low / Medium / High / Ultra change resolution scale, volumetric fog, shadows, ambient occlusion, scatter density and particle counts, and never change what the player can see that matters (stealth reads `LightField`, not pixels).

## 10. Tests
`tools/qa/run_tests.sh` runs unit tests and scene smoke tests headless. `tools/qa/autoplay.sh` plays every chapter start to finish with the autopilot and fails on any script error, stall or death loop. Both run in CI.
