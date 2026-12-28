class_name NightSky
extends Node3D
## Sky, air and the loom of a scene. One per chapter; give it a [Mood].
##
## [codeblock]
## $NightSky.blend_to(preload("res://data/world/moods/house.tres"), 6.0)
## $NightSky.flare(PI, 1.0)     # a far fire in the south
## [/codeblock]

const GLOWS := 6
const OPEN_SKY := preload("res://src/world/sky/sky_dome.gdshader")
const SKY_IN_AIR := preload("res://src/world/sky/sky_in_air.gdshader")

@export var mood: Mood:
	set(value):
		mood = value
		if is_node_ready():
			_apply(mood)

## Another roof than the dead sky, such as the vault of the Country of Silence. A mood's
## glows and flares have no meaning there; its zenith and horizon do.
@export var dome_material: ShaderMaterial

## 0 to 1. Chapter 4 takes the ambient light and the loom away with this.
@export_range(0.0, 1.0) var darkness := 0.0:
	set(value):
		darkness = value
		if is_node_ready():
			_apply(_shown)

var _shown: Mood
var _tween: Tween
var _flare_in := 9.0
var _flare_time := -1.0
var _flare_bearing := 0.0
var _flare_size := 1.0
var _preset: QualityPreset

@onready var _world: WorldEnvironment = $WorldEnvironment
@onready var _loom: DirectionalLight3D = $Loom
@onready var _dome: MeshInstance3D = $Dome
@onready var _ash: GPUParticles3D = $Ash
@onready var _embers: GPUParticles3D = $Embers
@onready var _mist: Node3D = $Mist


func _ready() -> void:
	# The scene is shared between chapters; its environment must not be.
	_world.environment = _world.environment.duplicate()
	if dome_material:
		_dome.material_override = dome_material
	WorldQuality.register(self)
	if mood == null:
		mood = Mood.new()
	_apply(mood)


func environment() -> Environment:
	return _world.environment


## Slides from the current mood to [param target] over [param seconds].
func blend_to(target: Mood, seconds: float) -> void:
	var from := _shown
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(
		func(amount: float) -> void: _apply(from.mixed(target, amount)),
		0.0,
		1.0,
		maxf(seconds, 0.01)
	)
	_tween.finished.connect(func() -> void: mood = target)


## A distant fire on the horizon that swells and dies in about five seconds.
func flare(bearing: float, size := 1.0) -> void:
	_flare_bearing = bearing
	_flare_size = size
	_flare_time = 0.0


func apply_quality(preset: QualityPreset) -> void:
	_preset = preset
	var env := _world.environment
	env.volumetric_fog_enabled = preset.volumetric_fog
	env.ssao_enabled = preset.ambient_occlusion
	env.ssil_enabled = preset.indirect_light
	env.ssr_enabled = preset.reflections
	env.glow_enabled = preset.glow
	_loom.shadow_enabled = preset.directional_shadows
	_loom.shadow_caster_mask = (
		RenderLayers.EVERYTHING
		if preset.shadowed_lights > 4
		else RenderLayers.WORLD | RenderLayers.MONUMENT
	)
	if _shown:
		_apply(_shown)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	_ash.global_position = eye
	_embers.global_position = eye
	var ground := eye.y - 1.7
	var region := Region.at(get_tree(), eye)
	if region:
		ground = region.height_at(eye)
	var sheets := _mist.get_children()
	for index in sheets.size():
		var sheet := sheets[index] as MeshInstance3D
		var target := ground + 0.35 + index * 0.55
		sheet.global_position = Vector3(
			eye.x, lerpf(sheet.global_position.y, target, 1.0 - exp(-delta * 0.8)), eye.z
		)
	_run_flares(delta)
	part_the_leaves(get_tree())


## Tells grass and bushes where the player is, so that they bend aside.
static func part_the_leaves(tree: SceneTree) -> void:
	var player := tree.get_first_node_in_group(&"player") as Node3D
	if player:
		var at := player.global_position
		RenderingServer.global_shader_parameter_set(&"nv_player", Vector4(at.x, at.y, at.z, 0.6))


func _run_flares(delta: float) -> void:
	if _shown.flare_every > 0.0:
		_flare_in -= delta
		if _flare_in <= 0.0:
			_flare_in = _shown.flare_every * randf_range(0.6, 1.5)
			flare(randf() * TAU, randf_range(0.35, 1.0))
	if _flare_time < 0.0:
		return
	_flare_time += delta
	# A quick bloom, a stumble, and a long dying.
	var t := _flare_time
	var level := smoothstep(0.0, 0.5, t) * exp(-t * 0.75) * (0.8 + 0.2 * sin(t * 17.0))
	if t > 7.0:
		_flare_time = -1.0
		level = 0.0
	var material := _dome.material_override as ShaderMaterial
	material.set_shader_parameter(
		&"flare", Vector4(_flare_bearing, 0.22 * _flare_size, 0.0, level * 0.28 * _flare_size)
	)


func _apply(m: Mood) -> void:
	_shown = m
	var light := 1.0 - darkness
	var env := _world.environment
	env.ambient_light_color = m.ambient_colour
	env.ambient_light_energy = m.ambient_energy * light
	env.fog_light_color = m.fog_colour
	env.fog_light_energy = lerpf(0.06, 1.0, light)
	env.fog_density = m.fog_most
	env.fog_depth_end = m.fog_reach
	env.fog_depth_curve = m.fog_curve
	env.fog_height = m.fog_height
	env.fog_height_density = m.fog_height_density
	env.volumetric_fog_density = m.volume_density
	env.volumetric_fog_albedo = m.volume_albedo
	env.volumetric_fog_emission = m.volume_glow * light
	env.volumetric_fog_anisotropy = m.volume_anisotropy
	env.tonemap_exposure = m.exposure
	env.glow_intensity = m.bloom
	env.adjustment_contrast = m.contrast
	_loom.light_color = m.loom_colour
	_loom.light_energy = m.loom_energy * light
	_loom.visible = m.loom_energy * light > 0.001
	_loom.rotation = Vector3(-deg_to_rad(m.loom_height), PI - deg_to_rad(m.loom_bearing), 0.0)
	_apply_dome(m, light)
	_apply_particles(m, light)
	RenderingServer.global_shader_parameter_set(
		&"nv_wind", Vector4(m.wind.x, m.wind.y, m.wind_strength, m.wind_strength)
	)
	var haze := m.fog_colour.srgb_to_linear() * light
	RenderingServer.global_shader_parameter_set(
		&"nv_haze", Vector4(haze.r, haze.g, haze.b, m.fog_most)
	)


func _apply_dome(m: Mood, light: float) -> void:
	var material := _dome.material_override as ShaderMaterial
	if dome_material == null:
		var in_air := m.air_before_sky and _preset.volumetric_fog
		material.shader = SKY_IN_AIR if in_air else OPEN_SKY
		var haze := m.fog_colour.srgb_to_linear() * lerpf(0.06, 1.0, light)
		var share := m.fog_most if in_air else 0.0
		material.set_shader_parameter(&"haze", Vector4(haze.r, haze.g, haze.b, share))
	var shapes := PackedVector4Array()
	var colours := PackedVector4Array()
	for index in GLOWS:
		var shape := Vector4.ZERO
		var colour := Color.BLACK
		if index < m.glows.size():
			var g := m.glows[index]
			shape = Vector4(deg_to_rad(g.x), deg_to_rad(g.y), deg_to_rad(g.z), g.w * light)
			colour = (
				m.glow_colours[index].srgb_to_linear()
				if index < m.glow_colours.size()
				else Color.WHITE
			)
		shapes.append(shape)
		colours.append(Vector4(colour.r, colour.g, colour.b, 1.0))
	material.set_shader_parameter(&"glow_shape", shapes)
	material.set_shader_parameter(&"glow_colour", colours)
	material.set_shader_parameter(&"zenith", m.zenith * light)
	material.set_shader_parameter(&"horizon", m.horizon * light)
	material.set_shader_parameter(&"vapour", m.vapour)
	material.set_shader_parameter(&"flare_colour", m.flare_colour)


func _apply_particles(m: Mood, light: float) -> void:
	_ash.amount_ratio = m.ash * _preset.particles
	_ash.emitting = m.ash > 0.0
	_embers.amount_ratio = m.embers * _preset.particles
	_embers.emitting = m.embers > 0.0
	for index in _mist.get_child_count():
		var sheet := _mist.get_child(index) as MeshInstance3D
		sheet.visible = index < _preset.mist_sheets and m.mist > 0.0
		sheet.set_instance_shader_parameter(&"seed", float(index))
		var material := sheet.material_override as ShaderMaterial
		material.set_shader_parameter(&"colour", m.mist_colour * light)
		material.set_shader_parameter(
			&"thickness", m.mist * _preset.mist_gain * 1.6 / maxf(_preset.mist_sheets, 1.0)
		)
