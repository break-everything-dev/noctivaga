class_name SafeFrame
extends MarginContainer
## Keeps its content clear of the edges and, on very wide screens, from drifting apart.

## Share of the screen left free on each side.
const _SIDE := 0.055
const _TOP := 0.06
const _FOOT := 0.035

## Content never gets wider than this.
@export var widest := 1720.0


func _init(widest_content := 1720.0) -> void:
	widest = widest_content
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var side := roundi(maxf(size.x * _SIDE, (size.x - widest) / 2.0))
	add_theme_constant_override("margin_left", side)
	add_theme_constant_override("margin_right", side)
	add_theme_constant_override("margin_top", roundi(size.y * _TOP))
	add_theme_constant_override("margin_bottom", roundi(size.y * _FOOT))
