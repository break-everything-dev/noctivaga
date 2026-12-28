class_name LoadingCard
extends FadingControl
## Shown only if the next place takes a while to appear: the Word beats, and somebody gives advice.

const _PATIENCE := 0.6
const _DIAL := 46.0

var _word: WordRhythm = preload("res://data/tuning/word/true.tres")
var _figure := WordFigure.new()
var _age := 0.0
var _advice := ""


func _ready() -> void:
	super()
	_figure.radius = _DIAL


func _process(delta: float) -> void:
	super(delta)
	if is_wanted or visible:
		_age += delta
		queue_redraw()


func begin() -> void:
	_age = 0.0
	_advice = _pick_advice()
	appear()


func _draw() -> void:
	var shown := smoothstep(0.0, 1.0, (_age - _PATIENCE) / 0.4)
	if shown <= 0.0:
		return
	_figure.origin = Vector2(size.x - 150.0, size.y - 140.0)
	var ink := Look.color(self, &"text")
	_figure.paint_line(self, 0.0, 1.0, Color(Look.color(self, &"line_strong"), shown), 1.5)
	var time := fmod(_age, CallTrack.TURN)
	for index in _word.beats.size():
		var since := time - _word.beats[index]
		var share := _word.beats[index] / CallTrack.TURN
		var lit := exp(-since * 1.6) if since >= 0.0 else 0.0
		_figure.paint_mark(self, share, _word.weights[index], Color(ink, shown * (0.3 + 0.7 * lit)))
	var font_size := Look.fitting_size(Look.DISPLAY, _advice, Look.READING, size.x - 420.0)
	var wide := Look.DISPLAY.get_string_size(_advice, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(
		Look.DISPLAY,
		Vector2(size.x - 250.0 - wide, size.y - 129.0),
		_advice,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color(ink, shown)
	)


func _pick_advice() -> String:
	var choices := PackedStringArray()
	for index in range(1, 100):
		var text := TextCatalogue.find(StringName("loading.%02d" % index))
		if text.is_empty():
			break
		choices.append(text)
	return choices[randi() % choices.size()] if not choices.is_empty() else ""
