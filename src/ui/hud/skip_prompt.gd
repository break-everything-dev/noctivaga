class_name SkipPrompt
extends FadingControl
## Offers to skip a scene. It appears when the player touches something during one, and fills while
## the button is held.

const _STAY := 2.6
const _THICKNESS := 5.0

var _is_scene := false
var _left := 0.0
var _progress := 0.0
var _text := PromptText.new()


func _ready() -> void:
	super()
	_text.set_anchors_preset(PRESET_FULL_RECT)
	_text.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_text.font_size = Look.SMALL
	add_child(_text)
	Events.cutscene_changed.connect(_on_cutscene_changed)
	Events.skip_progressed.connect(_on_skip_progressed)
	Events.chapter_started.connect(func(_id: StringName) -> void: vanish())


func _process(delta: float) -> void:
	super(delta)
	_left -= delta
	if _progress <= 0.0 and (_left <= 0.0 or not _is_scene):
		leave()


func _unhandled_input(event: InputEvent) -> void:
	var is_press := event is InputEventKey or event is InputEventJoypadButton
	is_press = is_press or event is InputEventMouseButton
	if _is_scene and is_press and event.is_pressed():
		_offer()


func _draw() -> void:
	if _progress <= 0.0:
		return
	var wide := _text.text_width()
	var y := size.y - _THICKNESS / 2.0
	var from := Vector2(size.x - wide, y)
	draw_line(from, Vector2(size.x, y), Look.color(self, &"line"), 1.5)
	draw_line(from, from + Vector2(wide * _progress, 0.0), Look.color(self, &"text"), _THICKNESS)


func _offer() -> void:
	_text.text = tr(&"prompt.skip")
	_left = _STAY
	appear()


func _on_cutscene_changed(active: bool) -> void:
	_is_scene = active
	_progress = 0.0


func _on_skip_progressed(ratio: float) -> void:
	_progress = ratio
	if ratio > 0.0:
		_offer()
	queue_redraw()
