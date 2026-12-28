class_name ScaleRow
extends OptionRow
## A number on an engraved scale. The needle can be dragged.

const _NUMBER_SHARE := 0.3
const _DIVISIONS := 10
## The size of the interface moves the scale away from under the mouse, so it waits a little.
const _LAZY_KEY := &"interface.scale"
const _LAZY_TIME := 0.45

var _waiting: Variant
var _wait_left := 0.0


func _process(delta: float) -> void:
	super(delta)
	if _waiting != null:
		_wait_left -= delta
		if _wait_left <= 0.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			var chosen: Variant = _waiting
			_waiting = null
			super.set_to(chosen)


func value() -> Variant:
	return _waiting if _waiting != null else super()


func value_text() -> String:
	var number := value() as float
	match spec.get("unit", ""):
		"percent":
			return tr(&"unit.percent").format({"value": roundi(number * 100.0)})
		"degrees":
			return tr(&"unit.degrees").format({"value": roundi(number)})
		"frames":
			return tr(&"option.unlimited") if number <= 0.0 else str(roundi(number))
	return str(snappedf(number, 0.01))


func set_to(new_value: Variant) -> void:
	if key != _LAZY_KEY:
		super(new_value)
		return
	_waiting = new_value
	_wait_left = _LAZY_TIME
	_describe()


func adjust(direction: int) -> void:
	_set_number((value() as float) + (spec["step"] as float) * direction)


## A press does nothing sudden to a number.
func press() -> void:
	pass


func _draw_value(box: Rect2) -> void:
	var scale_box := _scale_box(box)
	var from := scale_box.position.x
	var wide := scale_box.size.x
	var y := box.get_center().y + 8.0
	Look.engrave(self, Vector2(from, y), Vector2(from + wide, y), true)
	for index in _DIVISIONS + 1:
		var x := from + wide * index / _DIVISIONS
		var long := 12.0 if index % 5 == 0 else 7.0
		draw_line(Vector2(x, y - long), Vector2(x, y), Look.color(self, &"line_strong"), 1.5)
	var low := spec["min"] as float
	var share := ((value() as float) - low) / ((spec["max"] as float) - low)
	var at := Vector2(from + wide * share, y)
	var ink := Look.color(self, &"text")
	draw_line(Vector2(from, y), at, ink, 3.0)
	draw_colored_polygon(
		[at + Vector2(-5, -20), at + Vector2(5, -20), at + Vector2(3, 7), at + Vector2(-3, 7)], ink
	)
	var number := Rect2(scale_box.end.x, box.position.y, box.end.x - scale_box.end.x, box.size.y)
	_write(
		value_text(),
		number.get_center() + Vector2(8.0, 0.0),
		number.size.x - 16.0,
		ink,
		Look.TEXT_STRONG
	)


func _click(at: Vector2, is_down: bool) -> void:
	if is_down and value_box().has_point(at):
		_set_by_place(at)


func _drag(at: Vector2) -> void:
	_set_by_place(at)


func _set_by_place(at: Vector2) -> void:
	var scale_box := _scale_box(value_box())
	var share := clampf((at.x - scale_box.position.x) / scale_box.size.x, 0.0, 1.0)
	_set_number(lerpf(spec["min"] as float, spec["max"] as float, share))


func _set_number(number: float) -> void:
	var low := spec["min"] as float
	var snapped := low + snappedf(number - low, spec["step"] as float)
	snapped = clampf(snapped, low, spec["max"] as float)
	set_to(roundi(snapped) if spec["type"] == "int" else snappedf(snapped, 0.0001))


func _scale_box(box: Rect2) -> Rect2:
	return Rect2(box.position.x + 8.0, 0.0, box.size.x * (1.0 - _NUMBER_SHARE) - 16.0, box.size.y)
