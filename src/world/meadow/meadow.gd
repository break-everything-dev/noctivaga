class_name Meadow
extends Node3D
## The prologue's evening, and the only sun in the game.
##
## [member age] is everything: 0 the last gold of a summer evening, 0.35 a red sun one can look
## at, 0.7 an ember, 1 the night of the Night Land with the meadow gone to ash. With
## [member roofed] it is the Underground Fields of the epilogue: the same place, rebuilt under
## metal and lit by one great lamp. It does not age there.

## Light walls send more of it back into the shadows than an open sky.
const _ROOF_GIVES_BACK := 1.25

const _GLOOMIEST := 0.86

@export_range(0.0, 1.0) var age := 0.0:
	set(value):
		age = value
		if is_node_ready():
			_show()
## What is left of the light after that goes out: 0 the grey after the sun, 1 almost nothing.
@export_range(0.0, 1.0) var gloom := 0.0:
	set(value):
		gloom = value
		if is_node_ready():
			_show()
@export var roofed := false:
	set(value):
		roofed = value
		if is_node_ready():
			_show()
@export_group("Course of the light")
@export var sun_colour: Gradient
@export var sun_energy: Curve
@export var sky_colour: Gradient
@export var haze_colour: Gradient
@export var ambient_energy: Curve
## Degrees clockwise from north, and above the horizon, at age 0. The sun sinks a little.
@export var sun_bearing := 13.0
@export var sun_height := 9.5

@onready var _sun: DirectionalLight3D = $Sun
@onready var _dome: MeshInstance3D = $Dome
@onready var _roof: Node3D = $Roof
@onready var _ground: GroundBody = $Land.find_children("*", "GroundBody", true, false)[0]
@onready var _world: WorldEnvironment = $WorldEnvironment
@onready var _motes: GPUParticles3D = $Motes
@onready var _ash: GPUParticles3D = $Ash


func _ready() -> void:
	_world.environment = _world.environment.duplicate()
	WorldQuality.register(self)
	_show()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"nv_age", 0.0)


func environment() -> Environment:
	return _world.environment


func apply_quality(preset: QualityPreset) -> void:
	var env := _world.environment
	env.volumetric_fog_enabled = preset.volumetric_fog
	env.ssao_enabled = preset.ambient_occlusion
	env.glow_enabled = preset.glow
	_sun.directional_shadow_mode = (
		DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		if preset.shadowed_lights > 4
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	)
	_motes.amount_ratio = preset.particles
	_ash.amount_ratio = preset.particles


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_motes.global_position = camera.global_position
		_ash.global_position = camera.global_position
	NightSky.part_the_leaves(get_tree())


func _show() -> void:
	var years := 0.0 if roofed else age
	RenderingServer.global_shader_parameter_set(&"nv_age", years)
	RenderingServer.global_shader_parameter_set(
		&"nv_wind", Vector4(0.75, 0.66, 0.05, 0.05) if roofed else _wind(years)
	)
	_ground.covered_with = &"grass" if years < 0.75 else &"ash"
	_roof.visible = roofed
	_dome.visible = not roofed
	var height := deg_to_rad(sun_height - years * 5.0)
	var bearing := deg_to_rad(sun_bearing)
	var direction := Vector3(sin(bearing) * cos(height), sin(height), -cos(bearing) * cos(height))
	(_dome.material_override as ShaderMaterial).set_shader_parameter(&"sun_direction", direction)
	_sun.basis = Basis.looking_at(-direction)
	_sun.light_color = sun_colour.sample(years)
	_sun.light_energy = sun_energy.sample(years)
	var env := _world.environment
	env.ambient_light_color = sky_colour.sample(years)
	var left := 1.0 - gloom * _GLOOMIEST
	(_dome.material_override as ShaderMaterial).set_shader_parameter(&"left", left)
	env.ambient_light_energy = ambient_energy.sample(years) * left
	env.fog_light_color = haze_colour.sample(years) * left
	env.fog_sun_scatter = 0.07 * (1.0 - smoothstep(0.1, 0.45, years))
	# The gold evening glows in its own haze; a red sun no longer has the strength.
	_sun.light_volumetric_fog_energy = lerpf(0.55, 0.12, smoothstep(0.12, 0.48, years))
	env.volumetric_fog_emission = haze_colour.sample(years) * 0.03
	if roofed:
		_light_lamps(env, direction)
	_motes.emitting = years < 0.5
	_ash.emitting = years > 0.55
	_sun.visible = _sun.light_energy > 0.002


## Made light. Those who hung it had read about the sun, and put it where the evening sun stood in
## the first meadow, low and warm and a little too steady: the last scene answers the first.
func _light_lamps(env: Environment, direction: Vector3) -> void:
	var vault := _roof.get_node(^"Vault") as GeometryInstance3D
	(vault.material_override as ShaderMaterial).set_shader_parameter(&"sun_direction", direction)
	env.ambient_light_energy *= _ROOF_GIVES_BACK


func _wind(years: float) -> Vector4:
	# A soft evening breeze that rises as the light goes, and at last blows steadily.
	return Vector4(0.75, 0.66, lerpf(0.42, 0.85, smoothstep(0.2, 0.9, years)), 0.5)
