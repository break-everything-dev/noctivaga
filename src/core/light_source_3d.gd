class_name LightSource3D
extends Node3D
## A light that creatures can see by. It draws nothing: put it beside the real light.
##
## Stealth reads these and never pixels, so what hides you is the same on every quality preset.

const GROUP := &"light_source"

## Metres at which the light has faded to nothing.
@export var radius := 8.0
## Exposure right beside the light. 1 is fully lit.
@export_range(0.0, 2.0) var strength := 1.0
## Share of the strength that comes and goes, as with fire.
@export_range(0.0, 1.0) var flicker := 0.0
## Flickers per second.
@export var flicker_rate := 5.0
## Whether it can be found with [method LightField.brightest_at]. Off for light without a place,
## such as a glow on the horizon.
@export var attracts := true
## Living fire: the things of the dark do not like to step into it, though they will in the end.
## Fire-holes set this; the Diskos does not.
@export var shelters := false

@onready var _phase := randf() * TAU


func _ready() -> void:
	add_to_group(GROUP)


## The strength at this moment, 0 when hidden.
func current_strength() -> float:
	if not is_visible_in_tree():
		return 0.0
	if flicker <= 0.0:
		return strength
	var time := Time.get_ticks_msec() * 0.001 * flicker_rate + _phase
	# Two unrelated sines read as fire; one reads as a machine.
	return strength * (1.0 - flicker * (0.5 + 0.25 * sin(time * TAU) + 0.25 * sin(time * 4.17)))


## Unoccluded contribution at [param distance] metres.
func reach(distance: float) -> float:
	if distance >= radius:
		return 0.0
	var falloff := 1.0 - (distance / radius) * (distance / radius)
	return current_strength() * falloff * falloff
