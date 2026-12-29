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
src/main/        the starting point: obeys the command line, puts game and interface together
src/qa/          autopilot and still capture, which play through the same input as a person
data/            JSON and .tres that designers edit without touching code
assets/          generated or imported media; every file is traceable through CREDITS.md
tools/           offline pipelines (Python, Blender, capture, QA). Nothing in the game depends on them at run time
tests/           unit and scene tests, headless
```

Rules: a folder may use `core` and `autoload` freely; `creatures`, `companion`, `player`, `world` never import from `chapters` or `ui`; `ui` listens to `Events` and never reaches into game objects. Scenes own their children; signals go up, calls go down.

## 2. Conventions

- 1 unit = 1 m. Y up, bodies face **-Z**. Imported models face +Z (glTF front), so every character scene holds the model under a `Model` node turned 180 degrees about Y.
- Files `snake_case`, classes `PascalCase`, signals in the past tense, private members `_underscored`. One class per file. Tabs. `gdformat` and `gdlint` must pass.
- The numbers that decide how it plays (speeds, damage, ranges, windows of time, difficulty) live in exported `Resource`s under `data/tuning/`. A constant that shapes only its own script may stay at the top of it, with a name and, where it is not obvious, a reason.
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
`move_forward/back/left/right`, `look_up/down/left/right`, `walk` (keyboard only), `sprint`, `crouch`, `dodge`, `strike`, `spin`, `listen`, `call`, `throw`, `interact`, `hand`, `frame` (look at landmark), `guide`, `pause`, `records`, `skip`.

### Audio buses
`Master` with children `Music`, `Ambience`, `SFX`, `Creatures`, `Voice`, `Aether`, `UI`. `World` groups Ambience+SFX+Creatures so that one fader can hush the world.

### Groups
`player`, `companion`, `creature`, `light_source`, `checkpoint`, `landmark`, `autopath`, `aether_source`, `perceptible` (whom creatures can notice), `fears_light` (creatures that shrink from the Diskos).

### Text
Every player-facing word is in `data/text/*.json`, each a flat dictionary of id to text. All files are loaded into the engine's translation server, so `tr(&"menu.resume")` works anywhere and a `Label` whose text is an id translates itself.

## 3. Autoloads

| Name | Owns | Main API |
|---|---|---|
| `Events` | Signals only, no state | see 3.1 |
| `Settings` | User options, applied live, saved to `user://settings.cfg` | `get_value(key)`, `set_value(key, value)`, `changed(key, value)`, `reset()`, `describe()` (every key, type, range, text: the options menu and the command line are both built from it) |
| `SaveGame` | One progress file plus chapter unlocks, `user://progress.json`, versioned, written atomically | `write(checkpoint, chapter, state)`, `read()`, `has_progress()`, `start_over()`, `remember(key, value)`, `recall(key, fallback)` (across chapters), `unlock_record(id)`, `has_record(id)`, `has_chapter(id)`, `wipe()` |
| `Audio` | Everything that makes sound except voice | `sfx(id, at=null, gain_db=0)`, `loop(id, node) -> handle`, `music(cue, fade, at=null)`, `music_time()`, `intensity(x)`, `ambience(id, fade)`, `hush(amount, time)`, `listening(on)` |
| `Speech` | Voice lines, subtitles, captions, queueing | `await say(line_id, at=null)`, `bark(set_id, at)`, `bark_next(set_id, at)` (joined to the line being spoken), `stop()`, `find_line(id)`, `caption(text_id, at)` |
| `Game` | Chapter flow, pausing, difficulty, retries, screen fades | `start_new()`, `resume()`, `goto_chapter(id, checkpoint)`, `finish_chapter()`, `destroyed(cause)`, `skip_encounter()`, `show_title()`, `hold_curtain()`, `release_curtain()`, `set_paused(on)`, `chapter`, `veil`, `difficulty` |

`Game` answers the `pause` action itself and sends `pause_changed`; the interface shows the menu. Without a chapter on stage it sends `title_entered`. The interface is `src/ui/interface.tscn`, added by `src/main/main.gd` at the start and never freed; `docs/UI.md` describes it.

### 3.1 Events
The full list with a comment for each signal is `src/autoload/events.gd`. The ones most parts need:
```
noise_made(at: Vector3, radius: float, source: Node)      # radius: how far a normal ear hears it
word_sent(at: Vector3, true_word: bool, source: Node)
aether_call(at: Vector3, kind: StringName, source: Node)  # &"true" &"mute" &"hollow" &"stumbling"
aether_beat(at, weight, source)                           # one ring: weight 1 heavy, less = light
word_entry_started(rhythm), word_entry_tapped(index, offset, accepted), word_entry_finished(success), word_entry_left
player_ready(player), player_hurt(amount, source), player_destroyed(cause), vigour_changed(ratio)
diskos_changed(charge, spinning), listening_changed(active), dread_changed(amount)
stone_landed(at, radius), stone_lost(at), guide_pulsed(at, direction), interactable_focused(target)
awareness_changed(creature, state), attack_telegraphed(creature, seconds), camera_shaken(trauma, at)
checkpoint_reached(id), objective_changed(text_id), chapter_loading(id, checkpoint), chapter_started(id), chapter_finished(id)
speech_started(line), speech_finished(id), captioned(text, at), skip_progressed(ratio), cutscene_changed(active)
beat_started(chapter, beat), beat_finished(chapter, beat), thing_found(id), hint_requested(text_id), wordmark_requested(seconds)
record_unlocked(id), landmark_seen(id), title_entered, pause_changed(paused), input_device_changed(is_pad)
```

## 4. Core services

- **`LightField`** (static): `exposure_at(point) -> float` 0 dark to 1 fully lit. Sums members of group `light_source` (`LightSource3D`: `radius`, `strength`, optional flicker) with one occlusion ray each, cached for 0.1 s. This is the truth for stealth and is independent of rendering quality.
- **`Senses`** (component at the head): sight (range, angle, uses exposure and stance) and hearing (listens to `noise_made`), fills an awareness meter, emits state changes. All creatures share it, tuned by a `SensesProfile` resource. It notices `Perceptible` nodes, one of which sits in the player's chest and one in Naani's.
- **`Health`, `Hurtbox`, `Hitbox`, `DamageInfo`**: damage only ever travels Hitbox -> Hurtbox -> Health.
- **`StateMachine` / `State`**: nodes, one state per script, `enter(msg)`, `exit()`, `tick(delta)`, `physics_tick(delta)`.
- **`Sequence`**: cutscene director used by chapter scripts as plain awaited code: `await seq.say("ch3_010")`, `await seq.shot(camera_marker, seconds)`, `await seq.walk(actor, marker)`, `seq.wait(t)`, `seq.play(actor, anim)`. Handles letterbox, control locks, pausing and hold-to-skip: when skipped, every await returns at once and `seq.finish()` puts everything where it would have ended. Get one with `sequence()` inside a chapter. **Actors** (anyone a scene can direct) have `walk_to(point, speed)` awaitable, `place_at(transform)` and `play_animation(name)`.
- **`Balance`** (static): the only place where difficulty and assists become numbers: `damage_taken()`, `detection_speed()`, `tell_time()`, `word_window()`. Creatures multiply their tells by `Balance.tell_time()`; `Senses` and the player's `Hurtbox` already ask it.
- **`WordRhythm`** (data in `data/tuning/word/`), **`WordVoice`** (beats a rhythm out in the aether), **`WordEntry`** (judges tapping), **`AetherSource`** (a living presence, or a voice that calls and answers).
- **`Interactable`**, **`Checkpoint`**, **`KillVolume`**, **`Landmark`**: areas and markers to place in chapters.
- **`Surface`**: what the ground is: `surface_at(position)` on the body, metadata `surface`, or the `resource_name` of its physics material. Known: `ash`, `moss`, `rock`, `gravel`, `metal`, `water`, `grass`.
- **`Hunters`**: the creatures that are hunting right now, nearest first. The camera, the music, his remarks and the autopilot each hold one.
- **`RecordKeeper`** (inside `Game`): unlocks Records by itself from `beat_started` (`reach`), `beat_finished` (`survive`), `landmark_seen` (`look`, where `Landmark.id` is the beat id) and `thing_found` (`find`).
- **`Picture`** (static): camera attributes with the player's brightness; give them to any camera that fills the screen.
- **`TimeFlow`**: hit-stop and test speed. Nothing else touches `Engine.time_scale`.

**Every creature** joins `creature`, has a `Senses` and a `Hurtbox` with a `Health` if it can be fought (without one it can only be avoided), and sends `Events.attack_telegraphed(self, seconds)` before any blow can land. Its `DamageInfo.kind` is its name as in the text ids `destroyed.*` (`hound`, `humpt`, `silent_one`, `giant`), which is also the cause that `Game.destroyed(cause)` takes. The camera, the captions and the autopilot all rely on that announcement.

- **`Face`** (`core/face`, a `SkeletonModifier3D`): blinks, looks, smiles, worries, and speaks the lines of its speaker. Every body with a face gets one when it is put on stage (`Face.attach(body)` in the animators, `Extra` and `Sleepwalker`), so a scene only says what is felt: `Face.of(who).watch(target)`, `.smile_to(1.0, 1.2)`, `.worry_to(...)`, `.blink()`. Only lines of the channel `spoken` move a mouth.

## 5. Player API
```
class_name Player extends CharacterBody3D
lock(reason, may_look=false) / unlock(reason)   # controls; counted, never boolean
exposure() -> float; noise_radius() -> float; stance; is_listening()
diskos: Diskos                          # charge, spinning, spin(on), strike(), roar(), refill(); signals swung, swing_ended, struck, gathering, roared, ran_dry
hearing: NightHearing                   # depth 0..1, call_word(), await request_word() (the player taps it)
allow(action, on); arm(on)              # single abilities by action name; the Diskos with all it does
carry(node) / put_down()                # last_mile
take_hand(companion) / drop_hand()      # signals hand_taken, hand_dropped; bond.hand_anchor() is where she walks
set_dread(x); set_pull(direction, strength)
walk_to(point, speed) -> awaitable      # for sequences
place_at(transform); play_animation(name); rest()   # rest: sit down, for fire-holes
head_look(target or null)
camera: CameraRig                       # yaw(), forward(), aim(), take_over(from, seconds)
murmurs: Murmurs                        # idle_set, enabled: what he mutters by himself (docs/STORY.md, section 5)
tension: Tension                        # drives Audio.intensity from danger; turn off where a scene does it
```
The scene is `src/player/player.tscn`; `Chapter.begin` puts it on stage. Its parts (`Locomotion`, `Diskos`, `NightHearing`, `Bond`, `Pull`, `StoneThrower`, `CameraRig`...) each know one trade, and its `States` decide which of them is in charge. Timing comes from `data/tuning/player/`, never from animations.

### 5.1 Creatures
Place the brains, not the bodies: a `HoundPack` or `HumptBand` node brings its own creatures (`size`) and shares one mind among them; hounds or men put under it by hand join it. `SilentOne` and `Giant` are placed singly. Rough placement is enough, they find the ground themselves.
```
Creature         kind, set_dormant(on), place_at(t), walk_to(point, speed) awaitable, play_animation(name), release(); signals died, departed
HoundPack        size, route: Path3D, is_relentless, patience; prey, boldness, morale; signals howled(at), broken
HumptBand        size, is_gated, light_gate (0..1, set every frame in the gorge), is_relentless; nerve; signal scattered
SilentOne        route: Path3D, goes_round            # destroys on touch, cause &"silent_one"
Giant            work_places: Array[Marker3D], carries # no health: only the Roar moves him
WatcherEar       at the ear; stir, quiver, attention, monument: Watcher, is_listening, settle(); signals uneasy, quivering, woken, calmed
HousePull        in the door; is_awake, hold, strength; signals took_hold, let_go
```
- A new attack must call `AttackTurn.book()` (keeps all landings apart, across packs and kinds), set `quarry`, then `announce(seconds)` with the time until it **lands**. `PlayerView` says what the player can see; blows from outside it get a longer tell.
- `Unease.report(who, hush, dread)` is how several dreadful things share the sound mix and the player's dread. Do not call `Audio.hush` for a creature.
- `LightSource3D.shelters` marks living fire. Packs circle its edge and grow bolder; the Diskos does not shelter.
- Numbers are in `data/tuning/creatures/`. Models are found by name; without one a plain stand-in is shown.

### 5.2 Naani
`src/companion/naani.tscn`. She finds the player by herself, follows, warns, throws, rests and is carried without help from the chapter. Chapters direct her like any actor:
```
walk_to(point, speed) awaitable; place_at(t); play_animation(name); release()
set_following(on); collapse(); presence.answers = true   # answers the Word
is_at_peace(), is_hiding(); strength.ratio; signals seized(captor, seconds), freed
```
After a scene she comes back to herself as soon as the player is unlocked. `Player.take_hand` and `Player.carry` are all it takes for hands and arms. If a creature holds her, one blow of any kind frees her.

## 6. Chapters
Every chapter scene root extends `Chapter`:
```
@export var chapter_id: StringName
func begin(checkpoint: StringName)      # place the player, start music and ambience, run the opening
func _checkpoint(id)                    # rebuild the world as it is at this checkpoint
state: Dictionary; set_flag(id), has_flag(id)   # what survives a retry and a restart; JSON types only
await tell(beat)                        # speaks every line of a beat whose `when` holds(); voices[speaker] = node
func sequence() -> Sequence
func finish()                           # the next chapter follows
signal finished
```
The scene is `src/chapters/<id>/<id>.tscn` and its order is in `data/chapters.json`. A retry loads a fresh copy and calls `begin` again, so nothing has to be undone by hand. `src/chapters/arena` is a small example and a place to try things (`--chapter=arena`).
Checkpoints are `Checkpoint` nodes (fire-holes are one kind). Each chapter has an `AutoPath` (a chain of `AutoPoint` markers from start to finish with a gait and an optional action such as `SPIN`, `WAIT_DARK`, `WAIT_FLAG`, `INTERACT`, `THROW`, `WORD`). It powers **both** the player's `guide` pulse and the QA autopilot, so it can never quietly go out of date.

Terrain and placement are baked by the region builder (`docs/WORLD.md`) from a small text layout per region, into ordinary scenes that open and edit in the Godot editor.

### 6.1 The shared parts of story chapters

`src/chapters/common` holds what the chapters are built from. A chapter scene is a baked **region**, a `GroundedStage` with everything that was placed by hand, and a short script.

| Part | What it does |
|---|---|
| `StoryChapter`, `StagedChapter` | `tell_once(beat)`, `say_once(line)`, `tell_rest(beat)`, `teach(hint)`, `aim_for(objective)`, `play(cue)`. Beats are told in single file, and nothing that was heard is told again after a retry |
| `GroundedStage` | In it, y means height above the ground, so a region can be baked anew without moving anything |
| `Episode` | One encounter with its cast, its places and its own script. Asleep until the Wanderer is near its `heart`; left out when the journey is taken up beyond `over_from` |
| `StoryArea`, `StoryMoment` | Come here, and once: a beat, a hint, a goal, a flag. `await area.until_reached()` |
| `FireRest` | A fire-hole of the region as seat, checkpoint and story. Turn it so that -Z is the way onward |
| `CreatureErrand` | Sends a creature along a `Path3D` until something disturbs it, and again when it has calmed down |
| `Extra` | Somebody without a mind of his own, for scenes |
| `CircleOfLight`, `FarRoad`, `MeadowGate`, `HerStone`, `CloseLook` | Things that come back in more than one chapter |

`AutoPath` legs are straight lines: after baking a region, walk the chapter with `tools/qa/autoplay.sh <id>`, and add a point wherever a stone has come to stand in the way.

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

`data/script/barks.json` has the same shape. `data/text/ui.json` is one flat object, dotted key to text; `{listen}` and other action names in braces are replaced by the bound key or button (`{move}` and `{look}` stand for four actions each). `data/codex/records.json` lists the Records. `python3 tools/story/validate_script.py --stats` checks all of it.

Audio is `assets/audio/voice/<id>.ogg`. **If the audio is missing the line still runs** at reading speed, so nobody waits for anybody. A line with `"set": "name"` is spoken by `Speech.bark(&"name")`.

### Sound data
A sound exists as soon as `assets/audio/sfx/<id>_1.ogg` does; more numbers are variants. `data/audio/sfx.json` holds what differs from the defaults: `{ "<id>": { "bus": "SFX", "db": 0, "pitch": 0.05, "reach": 45, "size": 6, "loop": false, "caption": "caption.id" } }`. `data/audio/music.json`: `{ "cues": { "<cue>": { "loop": true, "layers": [ { "id": "drums", "file": "circle_drums.ogg", "fade_in": [0.4, 0.6], "fade_out": [0.8, 1.0], "positional": false } ] } } }`, where the fades are ranges of `Audio.intensity()` over which a stem comes and goes. A `positional` stem sounds from the node given to `Audio.music(cue, fade, at)`. 

Ids that the player and the aether ask for: `step_<surface>`, `stone_<surface>`, `dodge`, `land`, `throw`, `hurt`, `diskos_spin_up`, `diskos_spin_down`, `diskos_swing`, `diskos_hit`, `diskos_gather`, `diskos_roar`, `aether_heavy`, `aether_light`, `aether_miss`; as loops `diskos_hum`, `breath_easy`, `breath_hard`, `heart`. Hang `Audio.loop()` handles on nodes and move their `volume_db`; do not start and stop them.

## 8. Command line
Every option, chapter and checkpoint can be chosen here as well as in the menus; reading Records, resuming and passing an encounter need the menus. After `--`: `--chapter=ID`, `--checkpoint=ID`, `--set key=value` (repeatable, any key in `Settings.describe()`), `--list-settings`, `--reset-settings`, `--wipe-progress`, `--autoplay`, `--autoplay-speed=N`, `--manner=NAME`, `--film=SECONDS --out=DIR`, `--shots=FILE --out=DIR`, `--version`, `--help`. Parsed by `CommandLine`, carried out by `src/main/main.gd`. Autoplay and shots start from the default settings and neither read nor write the player's settings and progress.

**Looking at the game without playing it:** `tools/qa/shots.sh shots.json out/` renders the stills listed in a JSON file; the format is documented in `src/qa/still_capture.gd`.

## 9. Performance budget
60 fps at 1080p: **Low** on integrated graphics, **High** on a mid-range card. Per view: 2 M triangles, 2500 draw calls, 6 shadowed lights, 1 directional at most; video memory under 1.5 GB on High. Presets Low / Medium / High / Ultra change resolution scale, volumetric fog, shadows, ambient occlusion, scatter density and particle counts, and never change what the player can see that matters (stealth reads `LightField`, not pixels).

## 10. Tests
`tools/qa/run_tests.sh` runs unit tests and scene smoke tests headless. `tools/qa/autoplay.sh` plays every chapter start to finish with the autopilot and fails on any script error, stall or death loop. Both run in CI.
