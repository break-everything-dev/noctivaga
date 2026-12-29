# World: building the Night Land

How the ground, the sky and the light are made, and how to make more of them. Written for level designers first; the art pipeline and the numbers come after.

## 1. A region in ten minutes

A **region** is one walkable piece of land. You describe it in a text file, `data/regions/<id>.json`, and one command bakes it:

```
export PYTHON=/path/to/python3      # needs numpy, scipy, opencv-python-headless
export GODOT=/path/to/godot         # 4.7
tools/world/build_region.sh <id> --check     # 2 s: test the layout, draw build/regions/<id>/map.png
tools/world/build_region.sh <id> --no-nav    # bake, without navigation meshes
tools/world/build_region.sh <id>             # bake everything
```

Work in this loop: edit, `--check`, **look at `map.png`**, repeat. Bake only when the map is right. The command prints how far it is from start to finish and how long that takes to jog and to walk, and fails if a man cannot get there (steeper than 38 degrees, or blocked by stones).

The result is `assets/regions/<id>/<id>.tscn`. Instance it in the chapter scene at the origin. **Never edit anything in `assets/regions` by hand**: the next bake overwrites it. Put actors, triggers and tweaks in the chapter scene, beside the region.

To look at it: open the `.tscn` in the editor, or take stills with your own cameras (section 6).

## 2. Coordinates

Metres. The middle of the region is `[0, 0]`. A place is `[x, z]`: x grows to the right (east) and **z grows towards you (south)**, so north, "forward", is negative z. The map is drawn the same way up. `yaw` is in degrees clockwise from north. Heights come from the land, so you never give one unless you want to (`lift`, `height`).

## 3. The layout file

A complete example that you can copy is [`data/regions/vignette.json`](../data/regions/vignette.json): 256 m of dunes, a wall of basalt with one gap, and a fire-hole in a hollow.

| Key | What it is |
|---|---|
| `id`, `size`, `seed` | Name; `[width, depth]` in multiples of 64 (multiples of 128 make faster collision); any number. The same seed always gives the same land |
| `base` | `height`, `tilt: [per metre east, per metre south]` |
| `features` | The shape of the land, applied **in order** (below) |
| `ground` | What covers everything at first: `ash` (default), `sand`, `rock`, `scree`, `moss`, `cracked` |
| `surfaces` | What is painted over it, in order |
| `scatter` | What stands on it, in order. Large solid things first, small things last |
| `fire_holes` | `{"id", "at", "radius": 13, "lit": true, "clear": 3}` |
| `set_pieces` | `{"scene": "res://...", "at", "yaw", "scale", "lift" or "height", "clear", "props": {...}}`. `props` sets exported properties. May lie outside the region, for monuments |
| `markers` | `{"id", "at", "yaw", "clear"}`. Become `Marker3D` nodes: `region.marker(&"gate")` |
| `start`, `finish`, `through` | Marker ids (or fire-hole ids for `through`) that the walk check must connect, in order |
| `border` | `{"height": 9, "width": 36}`: the rim that keeps people in. Paths cut through it. `{"height": 0}` for none |
| `mood` | A `Mood` resource: sky, air, light (section 5). Leave it out if the chapter owns its `NightSky` |
| `navigation` | `{"player": true, "giant": false}` |
| `backdrop` | The land out to the horizon: `{"reach": 6000, "amp": 70, "scale": 1900, "height": 4, "sides": {"north": -300}, "teeth": {"stands": 22, "scale": [2.5, 10]}}`. `"cliffs": [{"points": [[x, z], ...], "height": 130, "width": 90}]` raises broken walls out there, to close a gorge that the region leaves open |

### Features

| Type | Fields (defaults) | Makes |
|---|---|---|
| `noise` | `scale`, `amp`, `octaves` 4, `kind` fbm / ridged / billow | General unevenness |
| `dunes` | `wavelength`, `amp`, `wind` 30 (degrees), `wander` 0.6 | Dunes with long backs and short slip faces |
| `ridge` | `points`, `height`, `width`, `profile` round / sharp / mesa, `ragged` 0.35, `taper` 0.2 | A wall or spine along a line |
| `valley` | `points`, `depth`, `width` (floor), `wall`, `ragged` 0.3, `taper` 0 | A gorge or stream bed |
| `cliff` | `points`, `height`, `width` 6, `reach` 60, `ragged` 3 | Lifts the ground on the **left** of the line |
| `hill`, `basin` | `at`, `radius`, `height` or `depth`, `flat` 0 to 0.9, `stretch` `[1, 1]` | A mound or a hollow |
| `crater` | `at`, `radius`, `depth`, `rim` | A pit with a lip |
| `plateau` | `height`, `area` | Levels an area to a given height |
| `profile` | `points` `[[z, height], ...]`, `axis` z, `soften` 12 | Long descents such as the Mighty Slope |
| `terraces` | `step`, `sharp` 0.8 | Steps |
| `path` | `id`, `points`, `width` 5, `shoulder` 14, `max_grade` 18, `rough` 0.12, `worn` 1 | A graded way that can always be walked. **Put paths last** |

Most features take an `area`, which also works in surfaces and scatter:
`{"circle": [x, z, r]}`, `{"polygon": [[x, z], ...]}`, `{"along": "path id" or [[x, z], ...], "width": 20}`, `{"band": "z", "from": -50, "to": 80}`; each with `falloff` (20) and `invert`.

### Surfaces and scatter

Both choose **where** with any mixture of conditions, and all of them must hold:

| Condition | Means |
|---|---|
| `slope: [0, 30]` | Degrees |
| `height: [-5, 12]` | Metres |
| `path: [2, 60]` | Metres from the edge of the nearest path |
| `noise: {"scale": 24, "over": 0.55}` | Patches about that size. `over` 0.4 is most of the land, 0.65 is a few clumps |
| `hollow: [0.10, 0.22]` | Low places |
| `near: {"what": "fire_holes", "within": 12}` | Round fires, markers or set pieces (`ids` picks some) |
| `area` | As above |

`surfaces`: `{"layer": "moss", "amount": 0.85, ...}`. Besides the six grounds there are two overlays, `wet` and `ember` (glowing cracks; use it with `cracked`).

`scatter`: `{"kit": "moss_bushes", "density": 9, "scale": [0.7, 1.4], ...}`. `density` is per 100 square metres before the conditions. `kit` is an item or group from `data/world/scatter_kit.json`, a list, or weights `{"rock_a": 3, "bones_a": 1}`. More fields: `bias` (higher means more small ones), `sink` (metres into the ground), `clear` (extra metres that solid things keep from paths), `overlap`. Groups: `hedges`, `elms`, `shells`, `steles`, `rocks`, `boulders`, `crags`, `basalt`, `teeth`, `moss_bushes`, `dead_shrubs`, `crystals`, `bones`; also `ash_grass`, `pebble`, `log_a`.

Hedges, posts and gravestones stand in a **row**: `{"kit": "hedges", "density": 1, "row": {"points": [[x, z], ...], "spacing": 3.5, "jitter": 0.1, "gaps": [[x, z, radius]]}}`. They turn to follow the line.

Bushes within 4 m of a path shrink to knee height, so that they never stand in front of the camera. `"low_near_path": 0` in a rule switches that off, where they are meant as cover.

Solid items (rocks, crags, basalt, teeth) get colliders and keep off the paths by themselves. Bushes hide a crouching man: see `cover_at`.

### What reads well

- One light, one silhouette, depth between them. Place the fire or the glow first, then the land around it.
- Three layers in every view: something black and near, something lit in the middle, something pale and far. Teeth and basalt are the near layer; the backdrop's teeth are the far one.
- Clump things. Patches of bushes with bare ground between them give cover, a route and a rhythm; an even sprinkle gives nothing.
- Keep the player's way a little lower than its sides: it hides the edges and leads the eye.
- A pass between two stands of basalt frames whatever lies behind it.

## 4. Asking the land

```
var region := Region.at(get_tree(), global_position)
region.height_at(p); region.normal_at(p)
region.surface_at(p)          # the painted layer: ash sand rock scree moss cracked
region.cover_at(p)            # 0 in the open to 1 deep in a bush; for a crouching man
region.marker(&"start"); region.path_points(&"way")
```
Footsteps use `Surface.of(body, position)`, which asks the ground's collider and returns the names in ARCHITECTURE.md. Ground and stones are on layer 1; stones are in the group `stone`.

Navigation meshes for a man are on the default map. Giants have their own: `agent.set_navigation_map(NavLayer.giant_map())`.

**Fire-holes** are `FireHole`: `lit`, `radius`, `flare()`, and `seat()`, a marker that faces the fire. They carry their own `LightSource3D`. Checkpoints and sitting down are the chapter's business.

## 5. Moods and the sky

`src/world/sky/night_sky.tscn` holds sky, fog, the *loom* (a faint light without a source that models the land), mist, ash and embers. It takes a `Mood`, a resource in `data/world/moods/`, which you edit in the inspector.

```
night_sky.blend_to(preload("res://data/world/moods/house.tres"), 6.0)
night_sky.flare(deg_to_rad(80), 1.0)     # a far fire that silhouettes the horizon
night_sky.darkness = 1.0                 # chapter 4: ambient light and loom go out
```

A closed place full of lit air (a gorge, a hall) needs `air_before_sky` in its mood; without it the sky shows as a dark hole between bright walls.

Rule: the horizon stays **lighter than the ground in front of it**. If a view is flat, raise `horizon` and `fog_colour` before touching the lights.

## 6. Stills

```
godot --path . --fixed-fps 24 --resolution 1280x720 --script res://tools/world/shots/take.gd -- OUT_DIR --file=my_shots.json [--preset=low] [id ...]
```
The simplest shot is the game's own view, over the shoulder of a man at x, z who faces `yaw`:
`{"id": "a", "scene": "res://assets/regions/vignette/vignette.tscn", "chase": [3.5, 13.5, -32, 3]}` (x, z, yaw, pitch down). For a free camera give `eye` and `look` as `[x, metres above the ground, z]`. All fields are listed at the top of `take.gd`.

## 7. Monuments and places

All are scenes that face -Z, at true size, with the origin on the ground. Place them as `set_pieces` (outside the region is fine) or in the chapter.

| Scene | What a chapter can do with it |
|---|---|
| `src/world/monuments/great_redoubt.tscn` | `lit` 0..1 (the dark climbs from the foot, slowly over the lowest cities), `go_dark(s)`, `light_up(s)` (window by window), `final_light` 0..1, `beat` 0..1 or `pulse(weight)`, `unsteady`, `await fire_weapon(0..2, target)`. The foot of each side is 4225 m from its middle, the Circle a mile further. The northern face (-Z) has the Great Gate |
| `watcher_ne.tscn`, `watcher_nw.tscn`, `watcher_s.tscn` | `stir` 0..1 (followed slowly), `shown_stir()`, signal `roused`; the North-East one has `ear_target` |
| `house_of_silence.tscn` | `regard` 0..1, `threshold()`. The door can be walked into. Nothing in it ever flickers. 109 m wide, 60 m deep behind the door, 160 m high: it needs level ground under all of that. Give the set piece `"clear": 70`, so that nothing at all stands on its hill, and lead a straight path to the steps |
| `lesser_redoubt.tscn` | `lit`, `unsteady`, `await last_light(10.0)`: the one time every window burns |
| `headland.tscn` | Things peer over the brow by themselves: `every`, `all_look` |
| `src/world/fire/gas_fountain.tscn` | `level` 0..1, set by whoever keeps its rhythm; `own_light`, `light_energy` |
| `src/world/fire/kiln_glow.tscn` | Goes in the mouth of a kiln; `belch()` |
| `src/world/places/red_pit.tscn`, `blue_fire_plain.tscn`, `quiet_city.tscn`, `glowing_dome.tscn`, `green_mist.tscn` | Far places, one to six kilometres out |
| `src/world/places/multitude.tscn` | Crowds with lamps along a `Path3D`: `line`, `count`, `nearest`, `farthest`, `swell` 0..1 when they sing, `lamps` 0..1 |
| `src/world/places/road_strip.gd` with `silent_road.tres` or `moving_road.tres` | A road along a `Path3D`; `speed` moves it |
| `src/world/places/silent_country.tscn` | The Country of Silence, whole: `Road.speed`, `Millions.swell` |
| `src/world/meadow/meadow.tscn` | The prologue: `age` 0..1 is everything. `roofed` makes it the Underground Fields. Region `Land`, markers `start`, `gate`, `mirdath`, `beyond` |
| `src/world/title/title_land.tscn` | Stands behind the title; `beat(weight)` |
| `src/fx/lens/lens.tscn` | One per scene with a camera: grain, listening, dread, hurt, and the beats of the Word on the ground. Follows `Events` by itself |

## 8. Quality presets and budgets

`data/world/quality/{low,medium,high,ultra}.tres`, written by `tools/world/godot/quality_presets.gd`. A node that cares calls `WorldQuality.register(self)` in `_ready` and implements `apply_quality(preset)`. Low has no volumetric fog: sheets of ground mist keep the look.

Before you hand over a region:
```
godot --headless --path . --script res://tools/world/godot/budget.gd -- <id>       # triangles, draws, lights along the paths
godot --headless --path . --script res://tools/world/godot/check_scenes.gd         # every scene and shader loads
```
The limits are 2 M triangles, 2500 draws and 6 shadowed lights in a view. What costs most is many stones of medium size: lower the `density` of `rocks`, or raise `bias`, first. Large lights skip small growth (`RenderLayers`), so a bush only throws a shadow by a fire-hole.

Worst view along the paths, main view only, estimated by `budget.gd` (it takes the finest LOD for a whole tile, so it errs on the high side):

| Region | Low | Medium | High | Ultra | Draws on High |
|---|---|---|---|---|---|
| circle | 1.2 M | 1.7 M | **2.2 M** | 2.5 M | 365 |
| gorge | 0.8 M | 1.5 M | **2.3 M** | 2.8 M | 195 |
| house | 1.1 M | 1.6 M | **2.1 M** | 2.5 M | 333 |
| lesser | 0.4 M | 0.5 M | 0.8 M | 0.9 M | 157 |
| vignette | 1.2 M | 1.6 M | 2.0 M | 2.4 M | 205 |
| meadow, silent_country | without grass and crowds 0.2 M; as drawn, 2.0 M and 0.2 M in the draft stills | | | | |

Three regions go a little over 2 M on High in their worst place; if a real card complains, thin out `rocks` there first. Measured with shadows and with everything the scene adds, on the same four views (`01`, `02`, `05`, `10` of the beauty shots): Low 0.8 to 1.1 M triangles and 140 to 260 draws; High 1.1 to 1.3 M and 330 to 380 draws in the three night views. Side by side, Low keeps the composition, the light and everything a player must see; it loses the glow in the air round fires and in the evening haze, because that is volumetric fog. **Nobody has yet measured frame times on a real graphics card**: that is the first thing to do with a machine that has one, starting with Low.

Textures on the card: terrain layers 16 MB, rocks 18 MB, leaves 2 MB, and about 16 bytes for each square metre of the region that is loaded.

## 9. Where the art comes from

| Command | Makes |
|---|---|
| `tools/world/fetch_sources.py CACHE` | Downloads the CC0 scans listed in `sources.json`, outside the repository |
| `tools/world/build_textures.py CACHE REPO` | Terrain layers, packed into two texture arrays |
| `tools/world/build_rocks.py CACHE REPO WORK` (Blender's Python) | Rocks from `rocks.json` |
| `tools/world/build_plants.py REPO WORK`, `build_basalt.py WORK`, `build_vents.py WORK`, `build_meadow.py REPO WORK`, `build_people.py WORK` | Plants, stones, vents, people |
| `tools/world/build_redoubts.py WORK`, `build_house.py WORK`, `build_watchers.py WORK` (the last with Blender's Python) | Monuments |
| `godot --headless --path . --script res://tools/world/godot/meshes_to_res.gd -- WORK res://assets/models/scatter` | Turns the `.glb` files in WORK into meshes with LODs and materials |
