class_name QualityPreset
extends Resource
## What one quality preset costs and shows. The four presets live in data/world/quality.
## Nothing here may change what the player needs to see: only how richly it is drawn.

@export_group("Air")
@export var volumetric_fog := true
## Froxel grid: width and height of a slice, and number of slices.
@export var volume_size := 64
@export var volume_depth := 64
@export var volume_filter := true
## Soft ground mist sheets, the stand-in for volumetric fog on Low.
@export_range(0, 6) var mist_sheets := 3
@export_range(0.0, 2.0) var mist_gain := 1.0

@export_group("Light")
@export var positional_shadow_size := 4096
@export var directional_shadow_size := 4096
@export var directional_shadows := true
@export_range(0, 5) var soft_shadows := 2
## Fires cast shadows for this many of the nearest lights.
@export var shadowed_lights := 6
@export var ambient_occlusion := true
@export var indirect_light := false
@export var reflections := false
@export var glow := true

@export_group("Detail")
@export_range(0.1, 1.0) var scatter_density := 1.0
@export_range(0.3, 2.0) var scatter_reach := 1.0
@export_range(0.1, 1.0) var particles := 1.0
## Pixels of error allowed before a finer LOD is used.
@export_range(0.5, 8.0) var lod_error := 1.0
@export var heat_shimmer := true
@export var grass_reach := 60.0

@export_group("Edges")
@export_enum("Off", "2x", "4x") var msaa := 1
@export var fxaa := true
@export_range(0, 4) var anisotropy := 2
