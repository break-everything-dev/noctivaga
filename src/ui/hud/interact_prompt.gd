class_name InteractPrompt
extends FadingControl
## Says what the interact button would do here.

var _prompt_id := &""
var _text := PromptText.new()


func _ready() -> void:
	super()
	fade_time = Look.QUICK
	_text.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_text)
	Events.interactable_focused.connect(_on_interactable_focused)
	Events.cutscene_changed.connect(func(_active: bool) -> void: leave())
	Events.chapter_started.connect(func(_id: StringName) -> void: vanish())


func _draw() -> void:
	Look.draw_soft_plate(
		self, size / 2.0, Vector2(_text.text_width() / 2.0 + 120.0, 32.0), 0.5, 0.6
	)


## The prompt on screen, or empty.
func prompt_id() -> StringName:
	return _prompt_id if is_wanted else &""


func _on_interactable_focused(target: Interactable) -> void:
	if target == null or target.prompt_id == &"":
		leave()
		return
	_prompt_id = target.prompt_id
	_text.text = tr(_prompt_id)
	appear()
	queue_redraw()
