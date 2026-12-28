class_name TitleBackdrop
extends ColorRect
## The dark, the one light, and the Word that now and then shows what stands beneath it.
##
## The Word goes out once in two of its own lengths. While music plays the beats keep to it: the
## title music is written in bars of the same length.

signal beaten(weight: float)

## Where the light and the horizon stand, as shares of the height.
const LIGHT_AT := 0.115
const HORIZON_AT := 0.745

const _SHADER := preload("res://src/ui/title/title_backdrop.gdshader")
const _PERIOD := 7.2
const _KEPT := 4

var _word: WordRhythm = preload("res://data/tuning/word/true.tres")
var _surface := ShaderMaterial.new()
var _clock := -0.7
var _ages := PackedFloat32Array([-1.0, -1.0, -1.0, -1.0])
var _weights := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _slot := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_surface.shader = _SHADER
	material = _surface
	resized.connect(_fit)
	_fit()
	_paint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_paint()


func _process(delta: float) -> void:
	for index in _KEPT:
		if _ages[index] >= 0.0:
			_ages[index] += delta
	var before := _clock
	_clock = _time_after(delta)
	if _clock < before:
		before = -0.001
	for index in _word.beats_between(before, _clock):
		_beat(_word.weights[index])
	_surface.set_shader_parameter(&"ages", Vector4(_ages[0], _ages[1], _ages[2], _ages[3]))
	_surface.set_shader_parameter(
		&"weights", Vector4(_weights[0], _weights[1], _weights[2], _weights[3])
	)
	_surface.set_shader_parameter(
		&"strength", lerpf(0.45, 1.0, Settings.get_value(&"comfort.flashes") as float)
	)


## Brings the light up from nothing, from 0 to 1.
func set_light(amount: float) -> void:
	_surface.set_shader_parameter(&"lit", amount)


func _time_after(delta: float) -> float:
	var music := Audio.music_time()
	if music > 0.0:
		return fmod(music, _PERIOD)
	return fmod(_clock + delta, _PERIOD) if _clock + delta >= 0.0 else _clock + delta


func _beat(weight: float) -> void:
	_ages[_slot] = 0.0
	_weights[_slot] = 1.0 if weight > 0.7 else 0.0
	_slot = (_slot + 1) % _KEPT
	beaten.emit(weight)


func _fit() -> void:
	_surface.set_shader_parameter(&"extent", size)
	_surface.set_shader_parameter(&"light", Vector2(size.x / 2.0, size.y * LIGHT_AT))
	_surface.set_shader_parameter(&"horizon", size.y * HORIZON_AT)


func _paint() -> void:
	var is_night := Look.glow(self) > 0.5
	# The dark here is darker than any plate.
	_surface.set_shader_parameter(
		&"ground", Color.BLACK if is_night else Look.color(self, &"ground")
	)
	_surface.set_shader_parameter(&"ink", Look.color(self, &"line_strong" if is_night else &"text"))
	for id: StringName in [&"ember", &"ember_core"]:
		_surface.set_shader_parameter(id, Look.color(self, id))
	_surface.set_shader_parameter(&"glow", Look.glow(self))
