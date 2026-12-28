class_name BindingCapture
extends MenuScreen
## Waits for the next key or button and hands it over. It can always be left: by the cancel key, or
## by waiting.

signal captured(event: InputEvent)

const _PATIENCE := 8.0
const _STICK := 0.6

var _action := &""
var _is_pad := false
var _left := _PATIENCE
var _wait := Label.new()


func _init(action: StringName, pad: bool) -> void:
	super()
	is_overlay = true
	backdrop = Backdrop.NONE
	_action = action
	_is_pad = pad


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 16)
	var ask := paragraph(
		tr(&"binding.press").format({"action": BindingBook.label_of(_action)}), &"Name"
	)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(ask)
	var way_out := PromptText.new()
	way_out.glyphs = {"cancel": Glyph.from_event(InputBindings.event_from_text("key:Escape"))}
	way_out.text = tr(&"binding.clear")
	list.add_child(way_out)
	_wait.theme_type_variation = &"Quiet"
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(_wait)
	add_child(Band.new(list))


func _process(delta: float) -> void:
	_left -= delta
	_wait.text = tr(&"binding.wait").format({"seconds": ceili(_left)})
	if _left <= 0.0:
		closed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		# Escape can only be bound to pausing, where it comes from.
		if event.is_pressed() and (_is_pad or _action != &"pause"):
			closed.emit()
			return
	if _is_usable(event):
		var clean := InputBindings.event_from_text(InputBindings.event_to_text(event))
		if clean != null:
			closed.emit()
			captured.emit(clean)


func _is_usable(event: InputEvent) -> bool:
	if _is_pad != Glyph.is_pad_event(event):
		return false
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) > _STICK
	return event.is_pressed() and not event.is_echo()
