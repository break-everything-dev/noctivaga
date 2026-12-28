class_name DiskosModel
extends Node3D
## The Diskos as it is seen: the disc turns with the spin, and its eight segments show the charge.
##
## The staff stands along +Y with the disc at its head. Until the real model exists a simple one
## of the same size stands in for it.

const MODEL_PATH := "res://assets/models/props/diskos.glb"
const _SEGMENTS := 8
## Turns per second at full spin; faster than the frame rate can show, so it is kept below that.
const _SPIN_RATE := 7.0
const _SWING_RATE := 11.0
const _LOWEST_HUM := 0.55
const _GLOW := 6.0
const _EMBER := 0.25
const _LIGHT := Color(0.62, 0.82, 1.0)

@export var diskos: Diskos

var _disc: Node3D
var _segments: Array[StandardMaterial3D] = []
var _turning := 0.0
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	var staff := _load_model() if ResourceLoader.exists(MODEL_PATH) else _build_stand_in()
	add_child(staff)
	# The lamp sits inside the disc; its own spokes would throw bars across the whole land.
	for mesh: GeometryInstance3D in staff.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hum = Audio.loop(&"diskos_hum", self)
	diskos.struck.connect(func(_target: Hurtbox, _info: DamageInfo) -> void: _turning *= 0.3)


func _process(delta: float) -> void:
	var is_swinging := diskos.attack.phase == Attack.Phase.SWING
	var wanted := _SWING_RATE if is_swinging else _SPIN_RATE * diskos.light.spin_ratio
	_turning = lerpf(_turning, wanted, 1.0 - exp(-6.0 * delta))
	_disc.rotate_object_local(Vector3.RIGHT, _turning * TAU * delta)
	_show_charge()
	if _hum != null:
		# The pitch climbs with the disc, as any wheel's does.
		_hum.volume_linear = diskos.light.spin_ratio
		_hum.pitch_scale = lerpf(_LOWEST_HUM, 1.0, diskos.light.spin_ratio)


## Full segments shine, the last one fades as it empties, and empty ones are dark.
func _show_charge() -> void:
	var filled := diskos.charge_ratio() * _SEGMENTS
	var heat := lerpf(_EMBER, _GLOW, maxf(diskos.light.spin_ratio, diskos.light.flash_ratio()))
	for index in _segments.size():
		_segments[index].emission_energy_multiplier = heat * clampf(filled - index, 0.0, 1.0)


func _load_model() -> Node3D:
	var staff := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	_disc = staff.find_child("disc") as Node3D
	for index in _SEGMENTS:
		var segment := staff.find_child("seg_%d" % index) as MeshInstance3D
		_segments.append(_glowing_material(segment.get_active_material(0)))
		segment.material_override = _segments[index]
	return staff


func _build_stand_in() -> Node3D:
	var staff := Node3D.new()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.018
	pole.bottom_radius = 0.018
	pole.height = 1.35
	staff.add_child(_instance(pole, _metal(), Vector3(0.0, 0.0, 0.0)))
	_disc = Node3D.new()
	_disc.position.y = 0.66
	staff.add_child(_disc)
	var blade := CylinderMesh.new()
	blade.top_radius = 0.17
	blade.bottom_radius = 0.17
	blade.height = 0.012
	var plate := _instance(blade, _metal(), Vector3.ZERO)
	plate.rotation.z = PI * 0.5
	_disc.add_child(plate)
	for index in _SEGMENTS:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.016, 0.02, 0.09)
		_segments.append(_glowing_material(_metal()))
		var angle := TAU * index / _SEGMENTS
		var segment := _instance(
			mesh, _segments[index], Vector3(0.0, cos(angle), sin(angle)) * 0.15
		)
		segment.rotation.x = angle
		_disc.add_child(segment)
	return staff


func _instance(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	return instance


func _metal() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.4, 0.42, 0.45)
	material.metallic = 0.8
	material.roughness = 0.35
	return material


func _glowing_material(base: Material) -> StandardMaterial3D:
	var material := base.duplicate() as StandardMaterial3D
	if not material.emission_enabled:
		material.emission_enabled = true
		material.emission = _LIGHT
	return material
