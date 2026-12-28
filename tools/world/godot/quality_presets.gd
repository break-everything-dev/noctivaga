extends SceneTree
## Writes the four quality presets, so that they can be compared and tuned in one place.
##
## Usage: godot --headless --path . --script res://tools/world/godot/quality_presets.gd

const PRESETS := {
	# Integrated graphics: no froxels, no AO, two shadowed fires; mist sheets carry the look.
	"low":
	{
		"volumetric_fog": false,
		"volume_size": 48,
		"volume_depth": 32,
		"volume_filter": false,
		"mist_sheets": 4,
		"mist_gain": 1.5,
		"positional_shadow_size": 1024,
		"directional_shadow_size": 1024,
		"directional_shadows": false,
		"soft_shadows": 0,
		"shadowed_lights": 2,
		"ambient_occlusion": false,
		"indirect_light": false,
		"reflections": false,
		"glow": true,
		"scatter_density": 0.45,
		"scatter_reach": 0.6,
		"particles": 0.4,
		"lod_error": 3.0,
		"heat_shimmer": false,
		"grass_reach": 28.0,
		"msaa": 0,
		"fxaa": true,
		"anisotropy": 1,
	},
	"medium":
	{
		"volumetric_fog": true,
		"volume_size": 56,
		"volume_depth": 48,
		"volume_filter": true,
		"mist_sheets": 2,
		"mist_gain": 1.0,
		"positional_shadow_size": 2048,
		"directional_shadow_size": 2048,
		"directional_shadows": true,
		"soft_shadows": 1,
		"shadowed_lights": 4,
		"ambient_occlusion": false,
		"indirect_light": false,
		"reflections": false,
		"glow": true,
		"scatter_density": 0.7,
		"scatter_reach": 0.8,
		"particles": 0.7,
		"lod_error": 1.8,
		"heat_shimmer": true,
		"grass_reach": 42.0,
		"msaa": 0,
		"fxaa": true,
		"anisotropy": 2,
	},
	"high":
	{
		"volumetric_fog": true,
		"volume_size": 80,
		"volume_depth": 72,
		"volume_filter": true,
		"mist_sheets": 3,
		"mist_gain": 1.0,
		"positional_shadow_size": 4096,
		"directional_shadow_size": 4096,
		"directional_shadows": true,
		"soft_shadows": 2,
		"shadowed_lights": 6,
		"ambient_occlusion": true,
		"indirect_light": false,
		"reflections": false,
		"glow": true,
		"scatter_density": 1.0,
		"scatter_reach": 1.0,
		"particles": 1.0,
		"lod_error": 1.0,
		"heat_shimmer": true,
		"grass_reach": 60.0,
		"msaa": 1,
		"fxaa": true,
		"anisotropy": 3,
	},
	"ultra":
	{
		"volumetric_fog": true,
		"volume_size": 128,
		"volume_depth": 96,
		"volume_filter": true,
		"mist_sheets": 4,
		"mist_gain": 1.0,
		"positional_shadow_size": 8192,
		"directional_shadow_size": 8192,
		"directional_shadows": true,
		"soft_shadows": 4,
		"shadowed_lights": 10,
		"ambient_occlusion": true,
		"indirect_light": true,
		"reflections": true,
		"glow": true,
		"scatter_density": 1.0,
		"scatter_reach": 1.4,
		"particles": 1.0,
		"lod_error": 0.6,
		"heat_shimmer": true,
		"grass_reach": 90.0,
		"msaa": 2,
		"fxaa": false,
		"anisotropy": 4,
	},
}


func _init() -> void:
	for id: String in PRESETS:
		var preset := QualityPreset.new()
		var values: Dictionary = PRESETS[id]
		for key: String in values:
			preset.set(key, values[key])
		print(id, " ", error_string(ResourceSaver.save(preset, WorldQuality.FOLDER % id)))
	quit()
