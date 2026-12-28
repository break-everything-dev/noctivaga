class_name SubtitleSample
extends Control
## A line as it will look in play, over a dark and a light part of a picture.

var _subtitles := Subtitles.new()


func _init() -> void:
	custom_minimum_size.y = 260.0
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	theme = Look.night()


func _ready() -> void:
	_subtitles.is_sample = true
	_subtitles.set_anchors_preset(PRESET_FULL_RECT)
	_subtitles.offset_bottom = -16.0
	add_child(_subtitles)
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: _show())
	_show()


func _show() -> void:
	_subtitles.clear()
	(
		_subtitles
		. show_line(
			{
				"id": &"sample",
				"speaker": "naani",
				"channel": "aether",
				"text": tr(&"first_run.sample"),
				"seconds": INF,
			}
		)
	)


## Words are hardest to read where fire lies behind them, so there is some.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.03))
	var land := Color(0.07, 0.075, 0.085)
	draw_rect(Rect2(0.0, size.y * 0.55, size.x, size.y * 0.45), land)
	var fire := Vector2(size.x * 0.62, size.y * 0.72)
	var reach := Vector2(size.x * 0.46, size.y * 0.42)
	draw_texture_rect(
		Ember.halo(), Rect2(fire - reach, reach * 2.0), false, Color(0.95, 0.42, 0.14)
	)
