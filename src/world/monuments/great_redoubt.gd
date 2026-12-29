class_name GreatRedoubt
extends Node3D
## The Last Redoubt: eight miles of grey metal, twelve hundred thousand lit embrasures.
##
## Place its origin at the middle of its base, at true scale: the foot of each side is 4225 m
## from there, the Circle a mile further. Everything can be animated:
## [codeblock]
## redoubt.beat = 1.0                     # all windows flare; let it fall back to 0 each beat
## redoubt.go_dark(6.0)                   # a wave of darkness climbs; the Tower is left
## create_tween().tween_property(redoubt, "final_light", 0.0, 3.0)
## redoubt.fire_weapon(1, target)         # one of three; returns when the glare has died
## [/codeblock]

signal weapon_fired(index: int)

const HEIGHT := 12900.0
const HALF_BASE := 4225.0
const _ALWAYS_WHOLE := 128.0

## 1 every window shines, 0 a black mountain. Between them the dark climbs from the foot.
@export_range(0.0, 1.0) var lit := 1.0:
	set(value):
		lit = value
		_shade(&"lit", value)
## The star in the Tower of Observation.
@export_range(0.0, 1.0) var final_light := 1.0:
	set(value):
		final_light = value
		if is_node_ready():
			(_star.material_override as ShaderMaterial).set_shader_parameter(&"power", value)
## 0 to 1, driven by the Master-Word: 1 on a heavy beat, about 0.45 on the light one.
@export_range(0.0, 1.0) var beat := 0.0:
	set(value):
		beat = value
		_shade(&"beat", value)
## Flickering of a failing current.
@export_range(0.0, 1.0) var unsteady := 0.0:
	set(value):
		unsteady = value
		_shade(&"unsteady", value)

## Metres above the foot at which the first windows are lit.
@export var lowest_window := 800.0:
	set(value):
		lowest_window = value
		_shade(&"first_window", value)

@onready var _body: MeshInstance3D = $Body
@onready var _haze: MeshInstance3D = $GoldenHaze
@onready var _star: MeshInstance3D = $FinalLight
@onready var _weapons: Node3D = $Weapons


func _ready() -> void:
	# Its own copies, so that two chapters or a test scene never share a state.
	_body.material_override = _body.material_override.duplicate()
	_haze.material_override = _haze.material_override.duplicate()
	_star.material_override = _star.material_override.duplicate()
	lit = lit
	final_light = final_light
	beat = beat
	unsteady = unsteady
	lowest_window = lowest_window
	# Its walls are drawn by their coordinates; a simplified mesh would bend them.
	_body.lod_bias = _ALWAYS_WHOLE


## All embrasures go out from the foot to the peak. The Final Light is not touched.
func go_dark(seconds: float) -> Tween:
	_shade(&"returning", 0.0)
	var tween := create_tween()
	tween.tween_property(self, "lit", 0.0, seconds)
	return tween


## The lamps are lit again, window by window, everywhere at once.
func light_up(seconds: float) -> Tween:
	_shade(&"returning", 1.0)
	var tween := create_tween()
	tween.tween_property(self, "lit", 1.0, seconds)
	return tween


## One flash of all windows that dies away. [param weight] 1 is a heavy beat.
func pulse(weight: float, fade := 0.55) -> void:
	var tween := create_tween()
	tween.tween_property(self, "beat", weight, 0.05)
	tween.tween_property(self, "beat", 0.0, fade).set_ease(Tween.EASE_OUT).set_trans(
		Tween.TRANS_SINE
	)


## Looses one of the three ancient weapons, 0 to 2, at a place in the Land.
func fire_weapon(index: int, target: Vector3) -> void:
	var beam := _weapons.get_child(index) as WeaponBeam
	weapon_fired.emit(index)
	await beam.fire(target)


func _shade(parameter: StringName, value: float) -> void:
	if is_node_ready():
		(_body.material_override as ShaderMaterial).set_shader_parameter(parameter, value)
		(_haze.material_override as ShaderMaterial).set_shader_parameter(parameter, value)
