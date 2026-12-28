class_name ObjectiveLine
extends FadingControl
## What he is trying to do, shown only when the player asks for the way.

const _STAY := 4.5
const _FONT_SIZE := 40

var _objective := &""
var _left := 0.0


func _ready() -> void:
	super()
	Events.objective_changed.connect(_on_objective_changed)
	Events.guide_pulsed.connect(func(_at: Vector3, _direction: Vector3) -> void: show_now())
	Events.chapter_finished.connect(func(_id: StringName) -> void: _objective = &"")
	Events.title_entered.connect(func() -> void: _objective = &"")


func _process(delta: float) -> void:
	super(delta)
	_left -= delta
	if _left <= 0.0:
		leave()


## The objective in words, or empty.
func wording() -> String:
	return TextCatalogue.find(_objective)


func show_now() -> void:
	if wording().is_empty():
		return
	_left = _STAY
	appear()
	queue_redraw()


func _draw() -> void:
	var middle := Vector2(size.x / 2.0, size.y / 2.0)
	var font_size := Look.fitting_size(Look.DISPLAY, wording(), _FONT_SIZE, size.x - 160.0)
	var wide := Look.DISPLAY.get_string_size(wording(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	Look.draw_shadow(self, Rect2(middle.x - wide / 2.0, middle.y - 24.0, wide, 48.0))
	draw_string(
		Look.DISPLAY,
		Vector2(middle.x - wide / 2.0, middle.y + font_size * 0.32),
		wording(),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Look.color(self, &"text")
	)


func _on_objective_changed(text_id: StringName) -> void:
	_objective = text_id
	if is_wanted:
		queue_redraw()
