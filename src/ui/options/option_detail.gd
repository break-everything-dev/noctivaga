class_name OptionDetail
extends VBoxContainer
## The right side of the options: what the chosen setting does, and a sample that changes with it.

const _SAMPLE_HEIGHT := 260.0

var _title := MenuScreen.paragraph("", &"Name")
var _text := MenuScreen.paragraph("")
var _sample: Control
var _sample_kind := &""


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)
	add_child(_title)
	add_child(_text)


func show_option(spec: Dictionary) -> void:
	_title.text = spec["label"]
	_text.text = spec["text"]
	if spec["type"] == "binding":
		_text.text = tr(&"binding.how")
		if String(spec["key"]).contains("look_"):
			_text.text += " " + tr(&"binding.mouse_look")
	_show_sample(_kind_for(spec["key"] as StringName))


func show_text(title: String, text: String) -> void:
	_title.text = title
	_text.text = text
	_show_sample(&"")


static func _kind_for(key: StringName) -> StringName:
	match key:
		&"video.brightness":
			return &"brightness"
		&"interface.subtitles", &"interface.subtitle_size":
			return &"subtitles"
		&"interface.subtitle_background", &"interface.speaker_names", &"interface.captions":
			return &"subtitles"
		&"game.rhythm_forgiveness", &"game.difficulty":
			return &"rhythm"
	return &""


func _show_sample(kind: StringName) -> void:
	if kind == _sample_kind:
		return
	_sample_kind = kind
	if _sample != null:
		_sample.queue_free()
		_sample = null
	match kind:
		&"brightness":
			_sample = CalibrationFigure.new()
		&"subtitles":
			_sample = SubtitleSample.new()
		&"rhythm":
			_sample = RhythmSample.new()
	if _sample != null:
		add_child(_sample)
