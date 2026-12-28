class_name CalibrationFigure
extends Control
## Two figures cut into black. When the brightness is right the left one can only just be seen and
## the right one cannot.

## Display values before the brightness setting. The picture multiplies in the same way.
const _TONES: PackedFloat32Array = [0.052, 0.014]
const _HEIGHT := 300.0

var _word: WordRhythm = preload("res://data/tuning/word/true.tres")
var _figure := WordFigure.new()


func _init() -> void:
	custom_minimum_size.y = _HEIGHT
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: queue_redraw())


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var brightness := Settings.get_value(&"video.brightness") as float
	for index in 2:
		var tone := _TONES[index] * brightness
		var middle := Vector2(size.x * (0.27 + 0.46 * index), size.y * 0.5)
		_draw_figure(middle, minf(size.y * 0.34, size.x * 0.16), Color(tone, tone, tone))


## The Redoubt within the dial of the Word: the sign of the game.
func _draw_figure(middle: Vector2, radius: float, tint: Color) -> void:
	_figure.origin = middle
	_figure.radius = radius
	_figure.paint_line(self, 0.0, 1.0, tint, 5.0)
	for index in _word.beats.size():
		_figure.paint_mark(self, _word.beats[index] / CallTrack.TURN, _word.weights[index], tint)
	var tall := radius * 0.62
	draw_colored_polygon(
		[
			middle - Vector2(0, tall),
			middle + Vector2(tall * 0.66, tall),
			middle + Vector2(-tall * 0.66, tall)
		],
		tint
	)
