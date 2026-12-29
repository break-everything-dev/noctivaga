# Art pipeline

Characters, creatures and props are made by code: sculpted with distance fields and parametric plates, painted per texel in numpy, animated from Mesh2Motion clips plus keyframes and inverse kinematics.

```
pip install -r tools/art/requirements.txt          # Python 3.13; brings Blender as a module
git clone https://github.com/Mesh2Motion/mesh2motion-app
python tools/art/build.py --m2m mesh2motion-app/static/assets [--only wanderer,diskos] [--draft] [--motion-only]
godot --headless --path . --import
```

| Where | What |
|---|---|
| `characters/`, `props/` | One module per model: its forms, surfaces, materials and clips |
| `lib/sdf.py`, `lib/model.py`, `lib/hard.py`, `lib/cloth.py` | Making surfaces: sculpting, plates, bevelled cages, draped cloth |
| `lib/paint.py`, `lib/noise.py` | Baked occlusion and edges, texel shaders, texture files |
| `lib/clips.py`, `lib/stage.py`, `lib/secondary.py` | Clips, posing controls and foot locking, cloak simulation |
| `lib/pipeline.py`, `lib/glb.py` | The steps in order; reading and writing glTF |
| `preview.gd` | Renders any model in the engine, against fire or in plain light |
| `faces.gd` | Renders a face that smiles, looks, opens its mouth or says a line |

`--motion-only` reuses the painted mesh kept in `build/art`, so clips can be reworked in seconds.
