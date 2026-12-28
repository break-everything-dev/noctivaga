class_name MenuItem
extends BaseButton
## One word to choose. The choice is shown three times over, so that nobody can miss it: the ember
## stands beside it, a line is drawn to it, and its letters come forward.

## Beside a plumb line, or beneath a horizon.
enum Stance { ASIDE, BENEATH }

## Room at the left for the line and the ember.
const INDENT := 58.0
const LINE_X := 16.0

const _HEIGHT := 64.0
const _DETAIL := 34.0
const _GROW := 0.18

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
## Drawn quietly although it can be chosen, as for something not reached yet.
var is_faint := false

var _drawn := 0.0


func _init(id: StringName = &"", action: Callable = Callable()) -> void:
	text_id = id
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	if action.is_valid():
		pressed.connect(action)


func _ready() -> void:
	mouse_entered.connect(grab_focus)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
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
		return Vector2(wide + 12.0, _HEIGHT)
	var high := _HEIGHT + (_DETAIL if not detail.is_empty() else 0.0)
	# Wide enough at the smallest size; more room is used if there is any.
	return Vector2(INDENT + wide * Look.SMALL / font_size, high)


## Where the ember stands when this is chosen, on the canvas.
func ember_point() -> Vector2:
	if stance == Stance.BENEATH:
		return global_position + Vector2(size.x / 2.0, 0.0)
	return global_position + Vector2(LINE_X, _HEIGHT / 2.0)


func _draw() -> void:
	var ink := Look.color(self, &"text" if has_focus() and not is_faint else &"text_quiet")
	var fitted := Look.fitting_size(
		Look.DISPLAY, wording(), font_size, size.x - (INDENT if stance == Stance.ASIDE else 0.0)
	)
	var wide := Look.DISPLAY.get_string_size(wording(), HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x
	var base := _HEIGHT / 2.0 + fitted * 0.3
	var x := INDENT if stance == Stance.ASIDE else (size.x - wide) / 2.0
	draw_string(
		Look.DISPLAY, Vector2(x, base), wording(), HORIZONTAL_ALIGNMENT_LEFT, -1, fitted, ink
	)
	if not detail.is_empty():
		var limit := maxf(size.x - INDENT, 10.0)
		draw_string(
			Look.TEXT,
			Vector2(x, _HEIGHT + Look.SMALL * 0.62),
			detail,
			HORIZONTAL_ALIGNMENT_LEFT,
			limit,
			Look.SMALL,
			Look.color(self, &"text_quiet")
		)
	if _drawn > 0.0:
		_draw_choice(x, wide, base)


func _draw_choice(x: float, wide: float, base: float) -> void:
	var ember := Look.color(self, &"ember")
	var y := base + 12.0
	var share := 1.0 - pow(1.0 - _drawn, 3.0)
	if stance == Stance.ASIDE:
		var from := Vector2(LINE_X + 14.0, _HEIGHT / 2.0)
		draw_line(from, from + Vector2((INDENT - LINE_X - 26.0) * share, 0.0), ember, 2.0)
		draw_line(Vector2(x, y), Vector2(x + wide * share, y), ember, 2.0)
	else:
		var middle := size.x / 2.0
		draw_line(Vector2(middle, 8.0), Vector2(middle, 8.0 + 6.0 * share), ember, 2.0)
		var half := wide / 2.0 * share
		draw_line(Vector2(middle - half, y), Vector2(middle + half, y), ember, 2.0)
