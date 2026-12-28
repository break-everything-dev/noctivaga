class_name DiskosLight
extends Node3D
## The light of the Diskos: a steady one while it spins and a flash for each blow.
##
## It drives the lamp that is drawn and the [LightSource3D] that creatures see together, so that
## what the player sees is always the truth about being seen.

const _FULL_ENERGY := 5.0
const _FLASH_ENERGY := 7.0

@export var lamp: OmniLight3D
@export var source: LightSource3D

## 0 at rest, 1 at full spin. The disc's turning and glow follow it too.
var spin_ratio := 0.0

var _tuning: DiskosTuning
var _is_spinning := false
var _flash := 0.0
var _flash_radius := 0.0
var _flash_time := 1.0
var _gathered := 0.0
var _gather_speed := 0.0


func setup(tuning: DiskosTuning) -> void:
	_tuning = tuning
	_update_lamp()


func set_spinning(on: bool) -> void:
	_is_spinning = on


func flash(radius: float, seconds: float) -> void:
	_flash = 1.0
	_flash_radius = radius
	_flash_time = seconds
	release()


## Brightness of the last flash, from 1 down to 0.
func flash_ratio() -> float:
	return maxf(_flash, _gathered)


## Swells slowly before the Roar.
func gather(seconds: float) -> void:
	_gather_speed = 1.0 / seconds


func release() -> void:
	_gathered = 0.0
	_gather_speed = 0.0


func _physics_process(delta: float) -> void:
	var step := delta / _tuning.spin_up_time
	spin_ratio = move_toward(spin_ratio, 1.0 if _is_spinning else 0.0, step)
	_flash = move_toward(_flash, 0.0, delta / _flash_time)
	_gathered = minf(_gathered + _gather_speed * delta, 1.0)
	_update_lamp()


func _update_lamp() -> void:
	# Light that comes on evenly looks electric; squaring it lets it bloom.
	var steady := spin_ratio * spin_ratio
	var burst := _flash * _flash
	var swell := _gathered * _gathered * 0.6
	source.strength = clampf(maxf(maxf(steady, burst), swell), 0.0, 1.0)
	source.radius = maxf(_tuning.spin_light_radius * maxf(steady, swell), _flash_radius * _flash)
	var comfort := Settings.get_value(&"comfort.flashes") as float
	lamp.omni_range = maxf(source.radius, 0.1)
	lamp.light_energy = (
		_FULL_ENERGY * maxf(steady, swell) + _FLASH_ENERGY * burst * lerpf(0.15, 1.0, comfort)
	)
	lamp.visible = lamp.light_energy > 0.01
