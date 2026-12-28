class_name RhythmSample
extends Control
## The Word with a bracket under each beat: how far from it a tap may fall.

var _word: WordRhythm = preload("res://data/tuning/word/true.tres")
var _figure := WordFigure.new()


func _init() -> void:
	custom_minimum_size.y = 150.0
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	_figure.bend = 0.0
	_figure.row_unit = 80.0


func _ready() -> void:
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: queue_redraw())


func _draw() -> void:
	_figure.row_length = size.x * 1.5
	_figure.origin = Vector2(size.x / 2.0, size.y * 0.42)
	_figure.paint_line(self, -0.05, 0.55, Look.color(self, &"line_strong"), 2.0)
	for index in _word.beats.size():
		var half := WordEntry.tolerance(_word, index, Balance.word_window()) / CallTrack.TURN
		var share := _word.beats[index] / CallTrack.TURN
		_figure.paint_mark(self, share, _word.weights[index], Look.color(self, &"text"))
		# Neighbouring brackets stand on different levels, so that wide ones stay apart.
		var down := -38.0 - 12.0 * (index % 2)
		var from := _figure.point(share - half, down)
		var to := _figure.point(share + half, down)
		var ink := Look.color(self, &"text")
		draw_polyline([from - Vector2(0, 7), from, to, to - Vector2(0, 7)], ink, 2.0, true)
