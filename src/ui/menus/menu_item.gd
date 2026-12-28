class_name MenuItem
extends BaseButton
## One word to choose. The choice is shown three times over, so that nobody can miss it: the ember
## stands beside it, a line is drawn to it, and its letters come forward.

## Beside a plumb line, or beneath a horizon.
enum Stance { ASIDE, BENEATH }

## Room at the left for the line and the ember.
const INDENT := 58.0
const LINE_X := 16.0

const _GROW := 0.18

## Room above the word for the ember, when it hangs beneath a horizon.
const _DROP := 12.0

## Text id of the item.
var text_id := &""
## A second line, already translated.
var detail := "":
	set(value):
		detail = value
		update_minimum_size()
		queue_redraw()
var stance := Stance.ASIDE
var font_size := Look.ITEM
## Height of the line with the item itself.
var height := 64.0
## Drawn quietly although it can be chosen, as for something not reached yet.
var is_faint := false

## If set, the ember stays on the upper edge of this control, for a menu that wraps.
var ember_line: Control

var _drawn := 0.0


func _init(id: StringName = &"", action: Callable = Callable()) -> void:
	text_id = id
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if action.is_valid():
		pressed.connect(action)


func _ready() -> void:
	pressed.connect(func() -> void: Audio.sfx(&"ui_accept"))
	mouse_entered.connect(_on_pointed)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_make_room)
	accessibility_name = wording()
	accessibility_description = detail


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _process(delta: float) -> void:
	var target := 1.0 if has_focus() else 0.0
	if _drawn != target:
		_drawn = move_toward(_drawn, target, delta / _GROW)
		queue_redraw()


func wording() -> String:
	return tr(text_id)


func _get_minimum_size() -> Vector2:
	var wide := Look.DISPLAY.get_string_size(wording(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if stance == Stance.BENEATH:
		return Vector2(wide + 12.0, height + _DROP)
	var high := height
	if not detail.is_empty():
		high += _detail_box().y + 22.0
	# Wide enough at the smallest size; more room is used if there is any.
	return Vector2(INDENT + wide * Look.SMALL / font_size, high)


func _detail_box() -> Vector2:
	return Look.TEXT.get_multiline_string_size(
		detail, HORIZONTAL_ALIGNMENT_LEFT, maxf(size.x - INDENT, 300.0), Look.SMALL
	)


## The second line may need two in some languages, which is only known once the width is.
func _make_room() -> void:
	if not detail.is_empty():
		update_minimum_size()


## Where the ember stands when this is chosen, on the canvas.
func ember_point() -> Vector2:
	if stance == Stance.BENEATH:
		var line := ember_line if ember_line != null else self
		return Vector2(global_position.x + size.x / 2.0, line.global_position.y)
	return global_position + Vector2(LINE_X, height / 2.0)


func _draw() -> void:
	var ink := Look.color(self, &"text" if has_focus() and not is_faint else &"text_quiet")
	var fitted := Look.fitting_size(
		Look.DISPLAY, wording(), font_size, size.x - (INDENT if stance == Stance.ASIDE else 0.0)
	)
	var wide := Look.DISPLAY.get_string_size(wording(), HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x
	var base := height / 2.0 + fitted * 0.3
	if stance == Stance.BENEATH:
		base += _DROP
	var x := INDENT if stance == Stance.ASIDE else (size.x - wide) / 2.0
	draw_string(
		Look.DISPLAY, Vector2(x, base), wording(), HORIZONTAL_ALIGNMENT_LEFT, -1, fitted, ink
	)
	if not detail.is_empty():
		draw_multiline_string(
			Look.TEXT,
			Vector2(x, height + Look.SMALL * 0.95),
			detail,
			HORIZONTAL_ALIGNMENT_LEFT,
			size.x - INDENT,
			Look.SMALL,
			-1,
			Look.color(self, &"text_quiet")
		)
	if _drawn > 0.0:
		_draw_choice(x, wide, base)


func _draw_choice(x: float, wide: float, base: float) -> void:
	var ember := Look.color(self, &"ember")
	var y := base + 12.0
	var share := 1.0 - pow(1.0 - _drawn, 3.0)
	if stance == Stance.ASIDE:
		var from := Vector2(LINE_X + 14.0, height / 2.0)
		draw_line(from, from + Vector2((INDENT - LINE_X - 26.0) * share, 0.0), ember, 2.0)
		draw_line(Vector2(x, y), Vector2(x + wide * share, y), ember, 2.0)
	else:
		var middle := size.x / 2.0
		draw_line(Vector2(middle, 9.0), Vector2(middle, 9.0 + 11.0 * share), ember, 2.0)
		var half := wide / 2.0 * share
		draw_line(Vector2(middle - half, y), Vector2(middle + half, y), ember, 2.0)


func _on_pointed() -> void:
	if InputWatch.is_pointing:
		grab_focus()
