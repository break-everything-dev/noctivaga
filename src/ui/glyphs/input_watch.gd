class_name InputWatch
extends Node
## Knows which device is in the player's hands right now, so that every prompt can show the right
## buttons. The interface owns one; anyone may read the static members.

## The pad in use has gone and there is no other.
signal pad_lost

## How the four face buttons of a pad are marked.
enum Family { LETTERS, SHAPES, SWAPPED }

const _STICK_THRESHOLD := 0.5
## Pixels the mouse has to move at once before it counts: a nudged table is not a choice.
const _MOUSE_THRESHOLD := 6.0
const _SHAPES_NAMES: PackedStringArray = [
	"ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"
]
const _SWAPPED_NAMES: PackedStringArray = ["nintendo", "switch", "joy-con", "joycon"]

static var is_pad := false
static var family := Family.LETTERS
## The mouse was moved since the last key or button. An entry that slides under a resting mouse,
## as when a list scrolls, has not been pointed at.
static var is_pointing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.is_pressed():
		_take_up_pad(event.device)
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) > _STICK_THRESHOLD:
			_take_up_pad(event.device)
	elif event is InputEventKey:
		is_pointing = false
		_set_pad(false)
	elif event is InputEventMouseButton:
		is_pointing = true
		_set_pad(false)
	elif event is InputEventMouseMotion:
		is_pointing = true
		if (event as InputEventMouseMotion).relative.length() > _MOUSE_THRESHOLD:
			_set_pad(false)


## The family a pad belongs to, judged by the name it gives itself.
static func family_of(pad_name: String) -> Family:
	var lower := pad_name.to_lower()
	for part in _SHAPES_NAMES:
		if lower.contains(part):
			return Family.SHAPES
	for part in _SWAPPED_NAMES:
		if lower.contains(part):
			return Family.SWAPPED
	return Family.LETTERS


func _take_up_pad(device: int) -> void:
	is_pointing = false
	var found := family_of(Input.get_joy_name(maxi(device, 0)))
	if found != family:
		family = found
		if is_pad:
			Events.input_device_changed.emit(true)
	_set_pad(true)


func _set_pad(now: bool) -> void:
	if now != is_pad:
		is_pad = now
		Events.input_device_changed.emit(now)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected and is_pad and Input.get_connected_joypads().is_empty():
		_set_pad(false)
		pad_lost.emit()
