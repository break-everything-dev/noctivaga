# Asset contract

The exact files that code may rely on. Art makes these; code loads these. If a file does not exist yet, use a primitive of the same size.

Licences: only CC0, public domain, MIT/BSD/Apache-2.0, OFL (fonts), CC BY (last resort, credited). **Never** NC, ND, SA, "free for personal use", or anything unclear. Never imitate the voice of a real person. Every outside source goes into `CREDITS.md` with its link, licence and what we did to it, in the same commit as the file.

## Characters: `assets/models/<name>/<name>.glb`
Origin at the feet, facing +Z, metres, one armature, materials named, up to 25k triangles for heroes, 12k for creatures, LODs made on import. Loops end in `-loop` in Blender/glTF so that Godot imports them as looping; code uses the name without the suffix.

| Name | Size | What it is | Animations |
|---|---|---|---|
| `wanderer` | 1.82 m with the helm | Lean man in close grey-metal plate over dark padded cloth, short heavy cloak, close helm that leaves the face shadowed, scrip and pouch at the belt. Seams that glow faintly (emission mask, driven by vigour) | `idle`, `idle_breath`, `walk`, `jog`, `sprint`, `crouch_idle`, `crouch_walk`, `walk_back`, `strafe_left`, `strafe_right`, `roll`, `strike_1`, `strike_2`, `strike_3`, `roar_charge`, `roar`, `spin_hold` (upper body), `listen_enter`, `listen`, `listen_walk`, `call`, `throw`, `hurt`, `fall`, `destroyed`, `sit_down`, `sit`, `stand_up`, `interact`, `push_door`, `hand_walk`, `hand_idle`, `carry_idle`, `carry_walk`, `carry_strike`, `kneel`, `kneel_idle`, `salute`, `stumble_run`, `jump_down` |
| `wanderer_plain` | 1.79 m | The same man at home: shirt, tunic, trousers, soft boots, bare head. No Diskos | the same names as `wanderer` |
| `naani` | 1.66 m | Adult woman, 24. Torn grey-white travelling dress over close dark layers, later his cloak; dark hair, tied; bare face (simple, calm, sculptural) | `idle`, `walk`, `jog`, `run`, `crouch_idle`, `crouch_walk`, `hand_walk`, `hand_idle`, `listen`, `point`, `throw`, `cower`, `startle`, `sit`, `stand_up`, `embrace`, `collapse`, `carried`, `lie`, `wake`, `call`, `turn` |
| `mirdath` | as naani | The same woman in a long pale summer dress, hair down | `idle_hum`, `turn`, `walk`, `reach` |
| `monstruwacan` | 1.75 m with the cap | Old man in long layered robes, instrument chain, staff | `idle`, `talk_1`, `talk_2`, `point`, `walk`, `bow`, `grieve` |
| `watchman` | 1.85 m | Redoubt man-at-arms, plainer armour, Diskos | `idle`, `salute_reversed`, `march`, `run`, `strike` |
| `youth` | as watchman | One of those who went before, helm gone | `trance_walk`, `wake`, `run` |
| `night_hound` | 1.5 m at the shoulder | Huge, gaunt, long-headed, near-hairless, too many teeth, pale eyes. Not a dog any more | `idle`, `sniff`, `trot`, `run`, `growl_crouch`, `lunge`, `bite`, `howl`, `hurt`, `die`, `circle_left`, `circle_right` |
| `humpt_man` | 1.9 m stooped | Massive shoulders, small low head, long arms, coarse hide | `idle`, `walk`, `run`, `sniff`, `throw`, `swing`, `flinch_light`, `hurt`, `die`, `crouch_hide` |
| `silent_one` | 3.2 m | A tall figure wholly wrapped in a grey shroud that never shows feet or face. Vertex-animated cloth | `glide`, `turn`, `reach` |
| `giant` | 6.2 m | Broken-proportioned, heavy, kiln-scorched | `idle`, `walk`, `look`, `swing`, `stagger`, `carry_walk` |

Bones shared by all humanoids: `head`, `hand_r`, `hand_l`, `spine_top`. The Diskos attaches at `hand_r`.

- `hand_r` and `hand_l` are attachment bones in the palm (the deforming bones are `wrist_*`): **+Y along whatever the hand holds, +Z out of the palm**. Attach a prop with an identity transform. `hand_r` is animated: the staff slides and turns in the hand, so keep the attachment on the bone at all times.
- `cloak_*` bones carry baked secondary motion. They may be overridden by a `SpringBoneSimulator3D`.
- All walking clips are made in place, begin as the left foot lands, and do not slide at the speeds in `data/tuning/anim_speeds.json` (metres per second at normal playback).
- `data/tuning/strike_windows.json` gives the seconds in which a blow lands, at normal playback.
- `turn` (`naani`, `mirdath`) turns the body 180 degrees to the left inside the clip: rotate the node by 180 degrees when it ends.
- **Carrying.** The Wanderer has a bone `carry`. Attach Naani's root there with an identity transform and play `carried` with his `carry_idle`, `carry_walk` or `carry_strike`.
- **The stone.** Naani's right hand stays closed round it in `carried`, `collapse` and `lie`: attach `stone_throwable` to her `hand_r`. `collapse` ends exactly where `lie` begins. `wake` first knocks the Word with that hand (`wake_knock` in `strike_windows.json` lists the four beats), then opens it (`wake_open`), then she opens her eyes and sits up.
- **Faces** (`wanderer`, `wanderer_plain`, `naani`, `mirdath`, `monstruwacan`, `youth`) have the bones below, all children of `head`. At rest their axes are those of the body: X to the figure's left, Y up, Z forward. For the right side mirror X. Clips move only the lids; `Face` (`src/core/face/face.gd`) moves all of them, so a scene sets `smile`, `worry` or `watch()` and leaves the bones alone.
- Meshes that can be hidden: `naani_cloak` (his cloak, once he has given it to her), `monstruwacan_staff`.
- Also made: `embrace` (both), `pinky` (both, facing each other 0.8 m apart: his left hand, her right).
- The `youth` is Corin: copper hair, a bandaged brow, no helm, no plate on his left arm.
- Emission is a mask for the seams, driven by vigour; textures lie beside each model as WebP.
- Made by `tools/art/build.py`; do not edit the `.glb` files by hand.

### Bones of a face
Rest positions are those of Naani's proportions before scaling, in metres from the floor and from the middle of the body.

| Bone | Rest (x, y, z) | What it moves | Useful range |
|---|---|---|---|
| `eyelid_l/r` | 0.031, 1.712, 0.059 | Upper lid | turn X 0 to 47 degrees (shut); down to -7 for a wide eye |
| `lidlow_l/r` | same | Lower lid; its rise makes a smile real | turn X 0 to -12 degrees (up) |
| `eye_l/r` | same | Eyeball | 25 degrees each way; turn Y looks left, X looks down |
| `jaw` | 0, 1.692, -0.004 | Lower lip, chin; the lips part on the line between them | turn X 0 to 5 degrees in speech, 8 for a cry |
| `mouth_l/r` | 0.023, 1.647, 0.066 | Corner of the mouth | out -2 to 7 mm, up -3 to 7 mm, back 0 to 5 mm |
| `cheek_l/r` | 0.041, 1.685, 0.052 | Cheek | up 0 to 6 mm, forward 0 to 4 mm |
| `brow_l/r` | 0.021, 1.735, 0.070 | Inner end of the brow | up -2 to 4 mm, in 0 to 2 mm |

The robed front row of the Last Road is baked from three of these heads: after rebuilding `youth`, `monstruwacan` or `naani`, run `tools/levels/bake_mourners.gd` again, or their faces no longer fit the textures.

Behind the lips lie a dark hollow and the upper teeth. The second UV set of these models says how strongly a surface catches a light from behind (hair 1, skin 0.6, cloth and steel 0.45); `src/core/look/rim.gdshader` draws it, and `src/core/look/character_import.gd` adds it to the materials on import (`import_script/path` in the `.glb.import`).

## Props: `assets/models/props/<name>.glb`
`diskos` (1.6 m staff, separate `disc` node that spins about its own X axis, 8 emissive segments `seg_0..7`), `fire_hole`, `scrip`, `cloak_bundle`, `spy_glass` (3 m brass and grey instrument), `instruments_a..d`, `tower_room` (Tower of Observation interior), `gate_hall`, `great_gate` (40 m, two leaves), `lift`, `meadow_gate`, `moving_road`, `bier`, `stone_throwable`, `conduit`, `ruin_a..f`, `door_lesser`, `kiln`, `weapon_ancient`, `diskos_stand` (origin under the staff), `armour_empty`.

Also `slate` (reads *Good news* / *look harder*), `sun_drawing`, `stone_of_cities`, `statue`, `bier_garment` (lies on the `bier` over Naani's `lie`).

Floor at y = 0, front towards +Z, moving parts are nodes with their origin at the hinge:

| Prop | Nodes and use |
|---|---|
| `diskos` | `disc` spins about X; `seg_0..7` are its lit cells (material `diskos_cell`) |
| `spy_glass` | `yoke` about Y, `tube` about X; eye-piece at 1.55 m on -Z |
| `instruments_a..d` | `needle_0..4` about Z; `ring` about Y; `drum` about X and `pens`; `tongue` about Z |
| `tower_room` | 18 m across, door on +Z, dais in the middle for `spy_glass`; the walls are drawn from inside only |
| `gate_hall` | runs from z = 0 to 72 m, 34 m wide, 42 m high, open at both ends; `great_gate` stands at z = 0, turned about |
| `great_gate` | `leaf_l`, `leaf_r` about Y; +Z is the Night Land; opening 30 by 40 m |
| `lift` | `lever` about X |
| `meadow_gate` | `gate` about Y |
| `moving_road` | repeats every 8 m along Z; `belt` moves in steps of 0.5 m without a visible jump |
| `conduit` | `core`; its light is the material `kit_current` |
| `weapon_ancient` | `yoke` about Y, `barrel` about X, `charge_0..5` light in turn |
| `door_lesser` | `leaf`, bent and open |

Architecture and machines share seven tiling materials, `kit_*.webp`, and plain ones named `kit_slit`, `kit_lamp`, `kit_current`, `kit_ember`, `kit_glass`. Dim `kit_slit` and `kit_lamp` to put out the lights. Occlusion is in the vertex colours. Collision is not included: build simple shapes in the scene.

## Monuments (made with the world): `assets/models/monuments/`
`great_redoubt`, `lesser_redoubt`, `watcher_ne`, `watcher_nw`, `watcher_s`, `house_of_silence`, `headland`, `road_silent`.

## Scatter: `assets/models/scatter/`
Rocks (from CC0 scans, retopologised, 3 sizes each), `moss_bush_a..d`, `dead_shrub_a..c`, `ash_grass`, `crystal_a..b`, `bones_a..b`.

## Audio: `assets/audio/`
Ogg Vorbis. Voice 44.1 kHz mono, -19 LUFS; music stereo, stems of equal length, -18 LUFS; sfx mono unless ambience.
`voice/<line id>.ogg`, `sfx/<id>_<n>.ogg`, `ambience/<id>.ogg`, `music/<cue>_<layer>.ogg`. The ids live in `data/audio/*.json`.
