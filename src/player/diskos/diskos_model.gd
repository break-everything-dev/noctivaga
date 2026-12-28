class_name DiskosModel
extends Node3D
## The Diskos as it is seen: the disc turns with the spin, and its eight segments show the charge.
##
## The staff stands along +Y with the disc at its head.

const _MODEL := preload("res://assets/models/props/diskos.glb")
const _SEGMENTS := 8
## Turns per second at full spin; faster than the frame rate can show, so it is kept below that.
const _SPIN_RATE := 7.0
const _SWING_RATE := 11.0
const _LOWEST_HUM := 0.55
const _GLOW := 6.0
const _EMBER := 0.25

@export var diskos: Diskos

var _disc: Node3D
var _segments: Array[StandardMaterial3D] = []
var _turning := 0.0
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	var staff := _MODEL.instantiate() as Node3D
	add_child(staff)
	_disc = staff.find_child("disc") as Node3D
	for index in _SEGMENTS:
		var segment := staff.find_child("seg_%d" % index) as MeshInstance3D
		_segments.append(segment.get_active_material(0).duplicate() as StandardMaterial3D)
		segment.material_override = _segments[index]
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
