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
| `backdrop` | The land out to the horizon: `{"reach": 6000, "amp": 70, "scale": 1900, "height": 4, "sides": {"north": -300}, "teeth": {"stands": 22, "scale": [2.5, 10]}}` |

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

`scatter`: `{"kit": "moss_bushes", "density": 9, "scale": [0.7, 1.4], ...}`. `density` is per 100 square metres before the conditions. `kit` is an item or group from `data/world/scatter_kit.json`, a list, or weights `{"rock_a": 3, "bones_a": 1}`. More fields: `bias` (higher means more small ones), `sink` (metres into the ground), `clear` (extra metres that solid things keep from paths), `overlap`. Groups: `rocks`, `boulders`, `crags`, `basalt`, `teeth`, `moss_bushes`, `dead_shrubs`, `crystals`, `bones`; also `ash_grass`, `pebble`, `log_a`.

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

Rule: the horizon stays **lighter than the ground in front of it**. If a view is flat, raise `horizon` and `fog_colour` before touching the lights.

## 6. Stills

```
godot --path . --fixed-fps 24 --resolution 1280x720 --script res://tools/world/shots/take.gd -- OUT_DIR --file=my_shots.json [--preset=low] [id ...]
```
The simplest shot is the game's own view, over the shoulder of a man at x, z who faces `yaw`:
`{"id": "a", "scene": "res://assets/regions/vignette/vignette.tscn", "chase": [3.5, 13.5, -32, 3]}` (x, z, yaw, pitch down). For a free camera give `eye` and `look` as `[x, metres above the ground, z]`. All fields are listed at the top of `take.gd`.

## 7. Quality presets

`data/world/quality/{low,medium,high,ultra}.tres`, written by `tools/world/godot/quality_presets.gd`. A node that cares calls `WorldQuality.register(self)` in `_ready` and implements `apply_quality(preset)`.

## 8. Where the art comes from

| Command | Makes |
|---|---|
| `tools/world/fetch_sources.py CACHE` | Downloads the CC0 scans listed in `sources.json`, outside the repository |
| `tools/world/build_textures.py CACHE REPO` | Terrain layers, packed into two texture arrays |
| `tools/world/build_rocks.py CACHE REPO WORK` (Blender's Python) | Rocks from `rocks.json` |
| `tools/world/build_plants.py REPO WORK`, `build_basalt.py WORK`, `build_vents.py WORK` | Everything that is generated |
| `godot --headless --path . --script res://tools/world/godot/meshes_to_res.gd -- WORK res://assets/models/scatter` | Turns the `.glb` files in WORK into meshes with LODs and materials |
