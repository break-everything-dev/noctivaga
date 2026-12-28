class_name DeathCard
extends FadingControl
## His light went out: the picture closes, one line, and then it is told again.

const _GENERIC := &"destroyed.generic"
const _CLOSE_AT := 0.35
const _CLOSE_TIME := 0.45

var _text := ""
var _age := 0.0


func _ready() -> void:
	super()
	fade_time = 0.3


func _process(delta: float) -> void:
	super(delta)
	if visible:
		_age += delta
		queue_redraw()


func begin(cause: StringName) -> void:
	_text = TextCatalogue.find(StringName("destroyed.%s" % cause))
	if _text.is_empty():
		_text = tr(_GENERIC)
	_age = 0.0
	appear()


func _draw() -> void:
	var closed := smoothstep(0.0, 1.0, (_age - _CLOSE_AT) / _CLOSE_TIME)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, closed))
	var font_size := Look.fitting_size(Look.DISPLAY, _text, 46, size.x * 0.86)
	var wide := Look.DISPLAY.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var ink := Look.color(self, &"text")
	ink.a *= closed
	var at := Vector2((size.x - wide) / 2.0, size.y * 0.5)
	draw_string(Look.DISPLAY, at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	# The last of the ember, going out.
	var left := clampf(1.0 - (_age - _CLOSE_AT) / 1.5, 0.0, 1.0)
	Ember.paint(self, Vector2(size.x / 2.0, size.y * 0.5 + 58.0), 7.0 * left, closed * left)
