class_name InteractPrompt
extends FadingControl
## Says what the interact button would do here.

var _prompt_id := &""
## Seconds the button must be held here, and has been so far.
var _hold := 0.0
var _held := 0.0
var _text := PromptText.new()


func _ready() -> void:
	super()
	fade_time = Look.QUICK
	_text.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_text)
	Events.interactable_focused.connect(_on_interactable_focused)
	Events.cutscene_changed.connect(func(_active: bool) -> void: leave())
	Events.chapter_started.connect(func(_id: StringName) -> void: vanish())


func _process(delta: float) -> void:
	super(delta)
	if _hold <= 0.0:
		return
	_held = _held + delta if Input.is_action_pressed(&"interact") and is_wanted else 0.0
	queue_redraw()


func _draw() -> void:
	var wide := _text.text_width()
	Look.draw_shadow(self, Rect2((size.x - wide) / 2.0, 6.0, wide, size.y - 12.0))
	if _held > 0.0:
		var half := _text.text_width() / 2.0
		var from := Vector2(size.x / 2.0 - half, size.y + 2.0)
		var done := clampf(_held / _hold, 0.0, 1.0)
		draw_line(from, from + Vector2(half * 2.0 * done, 0.0), Look.color(self, &"text"), 3.0)


## The prompt on screen, or empty.
func prompt_id() -> StringName:
	return _prompt_id if is_wanted else &""


func _on_interactable_focused(target: Interactable) -> void:
	if target == null or target.prompt_id == &"":
		leave()
		return
	_prompt_id = target.prompt_id
	_text.text = tr(_prompt_id)
	_hold = target.hold_seconds
	_held = 0.0
	if _hold > 0.0:
		_text.text = tr(&"hint.hold").format({"prompt": _text.text})
	appear()
	queue_redraw()
