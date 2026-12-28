class_name TutorialPrompt
extends FadingControl
## Teaches one thing at a time, when it is needed, and goes away as soon as it has been done.
##
## A hint names its actions in braces. When each of them has been used once the hint is learned: its
## line is drawn full and it leaves. A hint without an action leaves after it has been read.

const _LEAST := 1.6
const _MOST := 18.0
const _READING_SPEED := 14.0
const _FAREWELL := 0.7
## Travel of the mouse, in pixels, that counts as having looked about.
const _LOOKED_ABOUT := 500.0

## Hints that were followed. They are not shown again while the game runs.
static var _learned: Dictionary[StringName, bool] = {}

var _id := &""
var _age := 0.0
var _limit := 0.0
var _farewell := -1.0
var _open: Array[StringName] = []
var _asked := 0
var _looked := 0.0
var _text := PromptText.new()


func _ready() -> void:
	super()
	_text.set_anchors_preset(PRESET_FULL_RECT)
	_text.longest_line = 940.0
	add_child(_text)
	Events.speech_started.connect(_on_speech_started)
	Events.hint_requested.connect(show_hint)
	Events.chapter_started.connect(func(_chapter: StringName) -> void: vanish())


func _process(delta: float) -> void:
	super(delta)
	if not is_wanted:
		return
	_age += delta
	_watch_sticks()
	if _farewell >= 0.0:
		_farewell -= delta
		if _farewell <= 0.0:
			leave()
	elif _open.is_empty() and _asked > 0 and _age > _LEAST:
		_learned[_id] = true
		_farewell = _FAREWELL
	elif _age > _limit:
		leave()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_wanted:
		return
	if event is InputEventMouseMotion and &"look" in _open:
		_looked += (event as InputEventMouseMotion).relative.length()
		if _looked > _LOOKED_ABOUT:
			_open.erase(&"look")
	for action: StringName in _open.duplicate():
		if InputMap.has_action(action) and event.is_action_pressed(action):
			_open.erase(action)


func _draw() -> void:
	var middle := size.x / 2.0
	var high := _text.get_minimum_size().y
	var half := _text.text_width() / 2.0
	Look.draw_soft_plate(
		self, Vector2(middle, high / 2.0 + 3.0), Vector2(half + 130.0, high / 2.0 + 16.0), 0.5, 0.6
	)
	if _asked == 0:
		return
	# A rule beneath that fills as the actions are done.
	var y := high + 6.0
	var from := Vector2(middle - half, y)
	draw_line(from, Vector2(middle + half, y), Look.color(self, &"line_strong"), 1.5)
	var done := float(_asked - _open.size()) / _asked
	draw_line(from, from + Vector2(2.0 * half * done, 0.0), Look.color(self, &"text"), 3.0)


## Shows a hint by its text id, unless it was learned already or hints are off.
func show_hint(id: StringName) -> void:
	var text := TextCatalogue.find(id)
	if text.is_empty() or _learned.has(id) or not Settings.get_value(&"interface.hints"):
		return
	_id = id
	_text.text = text
	_age = 0.0
	_looked = 0.0
	_farewell = -1.0
	_open.assign(PromptText.actions_in(text))
	_asked = _open.size()
	_limit = _MOST if _asked > 0 else 2.0 + text.length() / _READING_SPEED
	appear()


## Forgets what was learned, for a new journey and for tests.
static func forget() -> void:
	_learned.clear()


func hint_id() -> StringName:
	return _id if is_wanted else &""


func _watch_sticks() -> void:
	for group: StringName in [&"move", &"look"]:
		if group not in _open:
			continue
		var parts := [&"move_left", &"move_right", &"move_forward", &"move_back"]
		if group == &"look":
			parts = [&"look_left", &"look_right", &"look_up", &"look_down"]
		for part: StringName in parts:
			if Input.is_action_pressed(part):
				_open.erase(group)


func _on_speech_started(line: Dictionary) -> void:
	if line.has("prompt"):
		show_hint(StringName(line["prompt"] as String))
