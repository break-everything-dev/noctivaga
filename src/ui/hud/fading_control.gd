class_name FadingControl
extends Control
## A part of the display that comes and goes. Nothing in play pops in or out.

## Seconds to appear or disappear.
@export var fade_time := Look.CALM

var is_wanted := false
## Something more important stands here now.
var gives_way := false
## 0 when gone, 1 when fully there.
var strength := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false


func _process(delta: float) -> void:
	strength = move_toward(strength, 1.0 if is_wanted and not gives_way else 0.0, delta / fade_time)
	visible = strength > 0.0
	modulate.a = smoothstep(0.0, 1.0, strength)


func appear() -> void:
	is_wanted = true


func leave() -> void:
	is_wanted = false


func vanish() -> void:
	is_wanted = false
	strength = 0.0
	visible = false
