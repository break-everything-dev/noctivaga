class_name Glyph
extends RefCounted
## One key, button or stick, drawn by hand in the manner of the interface: an engraved outline with
## cut corners for a key, a ring for a round button.
##
## The place of a face button is shown by a tick on its ring, so a player who does not know the
## letters of a pad can still find it. Nothing depends on colour.

enum Kind { KEY, MOUSE, MOUSE_MOVE, FACE, SHOULDER, TRIGGER, STICK, STICK_PRESS, CROSS, MENU }

const _STROKE := 0.055
const _ARROWS: Dictionary[Key, Vector2] = {
	KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN, KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT
}
const _FACE_PLACES: Dictionary[JoyButton, Vector2] = {
	JOY_BUTTON_A: Vector2.DOWN,
	JOY_BUTTON_B: Vector2.RIGHT,
	JOY_BUTTON_X: Vector2.LEFT,
	JOY_BUTTON_Y: Vector2.UP,
}
const _CROSS_PLACES: Dictionary[JoyButton, Vector2] = {
	JOY_BUTTON_DPAD_UP: Vector2.UP,
	JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2.LEFT,
	JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
}
## Names by family (letters, shapes, swapped). They are what is printed on the pad, not language.
const _FACE_LABELS: Dictionary[JoyButton, Array] = {
	JOY_BUTTON_A: ["A", "cross", "B"],
	JOY_BUTTON_B: ["B", "circle", "A"],
	JOY_BUTTON_X: ["X", "square", "Y"],
	JOY_BUTTON_Y: ["Y", "triangle", "X"],
}
const _SHOULDER_LABELS: Dictionary[JoyButton, Array] = {
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1", "L"],
	JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1", "R"],
}
const _TRIGGER_LABELS: Dictionary[JoyAxis, Array] = {
	JOY_AXIS_TRIGGER_LEFT: ["LT", "L2", "ZL"],
	JOY_AXIS_TRIGGER_RIGHT: ["RT", "R2", "ZR"],
}

var kind := Kind.KEY
## What is written on it. For the shapes of a pad, the name of the shape.
var label := ""
## Where it points: an arrow, a face button's place, or a stick's direction. Zero for none.
var direction := Vector2.ZERO
var mouse_button := MOUSE_BUTTON_NONE
## Text id of its name, for screen readers and messages. Empty if the label is the name.
var name_id := &""


static func from_event(event: InputEvent) -> Glyph:
	var glyph := Glyph.new()
	if event is InputEventKey:
		glyph._read_key(event as InputEventKey)
	elif event is InputEventMouseButton:
		glyph.kind = Kind.MOUSE
		glyph.mouse_button = (event as InputEventMouseButton).button_index
		glyph.name_id = StringName("input.mouse_%d" % glyph.mouse_button)
	elif event is InputEventJoypadButton:
		glyph._read_button((event as InputEventJoypadButton).button_index)
	elif event is InputEventJoypadMotion:
		glyph._read_axis(event as InputEventJoypadMotion)
	return glyph


## What to show for an action on the device in use. [code]move[/code] and [code]look[/code] stand
## for four actions each and become one stick, one mouse or four keys.
static func for_action(action: StringName, pad: bool) -> Array[Glyph]:
	if action in [&"move", &"look"]:
		return _for_directions(action, pad)
	var event := first_event(action, pad)
	if event == null:
		return []
	return [from_event(event)]


## The first binding of an action on one side: keyboard and mouse, or pad.
static func first_event(action: StringName, pad: bool) -> InputEvent:
	var events := events_of(action, pad)
	return events[0] if not events.is_empty() else null


static func events_of(action: StringName, pad: bool) -> Array[InputEvent]:
	var found: Array[InputEvent] = []
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			if is_pad_event(event) == pad:
				found.append(event)
	return found


static func is_pad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


## Its name in words, for screen readers.
func spoken() -> String:
	return tr(name_id) if name_id != &"" else label


func width(height: float) -> float:
	match kind:
		Kind.KEY:
			if direction != Vector2.ZERO:
				return height
			var text := Look.TEXT_STRONG.get_string_size(
				label, HORIZONTAL_ALIGNMENT_LEFT, -1, _label_size(height)
			)
			return maxf(height, ceilf(text.x + height * 0.62))
		Kind.MOUSE:
			return height * 0.74
		Kind.MOUSE_MOVE:
			return height * 1.3
		Kind.SHOULDER, Kind.TRIGGER, Kind.MENU:
			return height * 1.3
		Kind.STICK, Kind.STICK_PRESS:
			return height * 1.16
	return height


## Draws it with its top left corner at [param at].
func paint(item: CanvasItem, at: Vector2, height: float, ink: Color, back: Color) -> void:
	var box := Rect2(at, Vector2(width(height), height))
	match kind:
		Kind.KEY:
			_paint_key(item, box, ink, back)
		Kind.MOUSE, Kind.MOUSE_MOVE:
			_paint_mouse(item, box, ink, back)
		Kind.FACE:
			_paint_face(item, box, ink, back)
		Kind.SHOULDER, Kind.TRIGGER, Kind.MENU:
			_paint_upper(item, box, ink, back)
		Kind.STICK, Kind.STICK_PRESS:
			_paint_stick(item, box, ink, back)
		Kind.CROSS:
			_paint_cross(item, box, ink, back)


static func _for_directions(group: StringName, pad: bool) -> Array[Glyph]:
	if group == &"look" and not pad:
		var mouse := Glyph.new()
		mouse.kind = Kind.MOUSE_MOVE
		mouse.name_id = &"input.mouse_move"
		return [mouse]
	var names := ["forward", "left", "back", "right"]
	if group == &"look":
		names = ["up", "left", "down", "right"]
	var glyphs: Array[Glyph] = []
	var sticks: Dictionary[String, bool] = {}
	for part: String in names:
		var event := first_event(StringName("%s_%s" % [group, part]), pad)
		if event == null:
			continue
		var glyph := from_event(event)
		glyphs.append(glyph)
		sticks[glyph.label if glyph.kind == Kind.STICK else ""] = true
	if glyphs.size() == 4 and sticks.size() == 1 and not sticks.has(""):
		var stick := glyphs[0]
		stick.direction = Vector2.ZERO
		stick.name_id = &"input.stick_left" if stick.label == "L" else &"input.stick_right"
		return [stick]
	return glyphs


func _read_key(event: InputEventKey) -> void:
	kind = Kind.KEY
	var code := event.physical_keycode
	if code != KEY_NONE:
		# Bindings are places on the board. What is printed there depends on the layout.
		if DisplayServer.get_name() != "headless":
			var printed := DisplayServer.keyboard_get_label_from_physical(code)
			code = printed if printed != KEY_NONE else code
	else:
		code = event.keycode
	var written := OS.get_keycode_string(code)
	if _ARROWS.has(code):
		direction = _ARROWS[code]
	var short := TextCatalogue.find(StringName("key.%s" % written.to_lower().replace(" ", "_")))
	label = short if not short.is_empty() else written


func _read_button(button: JoyButton) -> void:
	var style := InputWatch.family as int
	if _FACE_PLACES.has(button):
		kind = Kind.FACE
		direction = _FACE_PLACES[button]
		label = _FACE_LABELS[button][style]
		if InputWatch.family == InputWatch.Family.SHAPES:
			name_id = StringName("input.%s" % label)
	elif _CROSS_PLACES.has(button):
		kind = Kind.CROSS
		direction = _CROSS_PLACES[button]
		name_id = StringName("input.pad_%d" % button)
	elif _SHOULDER_LABELS.has(button):
		kind = Kind.SHOULDER
		label = _SHOULDER_LABELS[button][style]
	elif button in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
		kind = Kind.STICK_PRESS
		label = "L" if button == JOY_BUTTON_LEFT_STICK else "R"
		name_id = StringName("input.pad_%d" % button)
	else:
		kind = Kind.MENU
		label = "back" if button == JOY_BUTTON_BACK else "start"
		name_id = StringName("input.%s" % label)


func _read_axis(event: InputEventJoypadMotion) -> void:
	if _TRIGGER_LABELS.has(event.axis):
		kind = Kind.TRIGGER
		label = _TRIGGER_LABELS[event.axis][InputWatch.family as int]
		return
	kind = Kind.STICK
	var is_left := event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]
	var is_across := event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]
	label = "L" if is_left else "R"
	direction = (Vector2.RIGHT if is_across else Vector2.DOWN) * signf(event.axis_value)
	name_id = &"input.stick_left" if is_left else &"input.stick_right"


# --- Drawing ---


func _paint_key(item: CanvasItem, box: Rect2, ink: Color, back: Color) -> void:
	var stroke := _stroke(box)
	var outline := _cut_corners(box.grow(-stroke / 2.0), box.size.y * 0.16)
	_plate(item, outline, ink, back, stroke)
	# The front edge of the key, so that it reads as something to press.
	var edge := box.end.y - box.size.y * 0.15
	item.draw_line(
		Vector2(box.position.x + box.size.y * 0.2, edge),
		Vector2(box.end.x - box.size.y * 0.2, edge),
		Color(ink, ink.a * 0.55),
		stroke * 0.7,
		true
	)
	var middle := box.get_center() - Vector2(0.0, box.size.y * 0.045)
	if direction != Vector2.ZERO:
		_arrow(item, middle, direction, box.size.y * 0.2, ink)
	else:
		_write(item, middle, label, _label_size(box.size.y), ink)


func _paint_mouse(item: CanvasItem, box: Rect2, ink: Color, back: Color) -> void:
	var stroke := _stroke(box)
	var middle := box.get_center()
	var high := box.size.y * (0.92 if kind == Kind.MOUSE else 0.66)
	var body := Rect2(middle - Vector2(high * 0.34, high / 2.0), Vector2(high * 0.68, high))
	var outline := _capsule(body)
	_plate(item, outline, ink, back, stroke)
	var split := body.position.y + high * 0.42
	item.draw_line(Vector2(body.position.x, split), Vector2(body.end.x, split), ink, stroke, true)
	if mouse_button == MOUSE_BUTTON_LEFT or mouse_button == MOUSE_BUTTON_RIGHT:
		var side := -1.0 if mouse_button == MOUSE_BUTTON_LEFT else 1.0
		var button := PackedVector2Array()
		for point in outline:
			if point.y <= split and (point.x - middle.x) * side >= 0.0:
				button.append(point)
		button.append(Vector2(middle.x + side * body.size.x / 2.0, split))
		button.append(Vector2(middle.x, split))
		button.append(Vector2(middle.x, body.position.y))
		item.draw_colored_polygon(Geometry2D.convex_hull(button), ink)
	var wheel := Vector2(middle.x, body.position.y + high * 0.2)
	if mouse_button == MOUSE_BUTTON_MIDDLE:
		item.draw_line(
			wheel - Vector2(0, high * 0.1), wheel + Vector2(0, high * 0.1), ink, high * 0.16
		)
	elif mouse_button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var turn := Vector2.UP if mouse_button == MOUSE_BUTTON_WHEEL_UP else Vector2.DOWN
		_arrow(item, wheel, turn, high * 0.12, ink)
	elif mouse_button in [MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		var number := "4" if mouse_button == MOUSE_BUTTON_XBUTTON1 else "5"
		_write(item, middle + Vector2(0, high * 0.2), number, roundi(high * 0.4), ink)
	else:
		item.draw_line(
			Vector2(middle.x, body.position.y), Vector2(middle.x, split), ink, stroke, true
		)
	if kind == Kind.MOUSE_MOVE:
		_four_arrows(item, middle, box.size.y * 0.5, box.size.y * 0.1, ink)


func _paint_face(item: CanvasItem, box: Rect2, ink: Color, back: Color) -> void:
	var stroke := _stroke(box)
	var middle := box.get_center()
	var radius := box.size.y * 0.43
	item.draw_circle(middle, radius, back, true, -1.0, true)
	item.draw_circle(middle, radius, ink, false, stroke, true)
	# A tick at the edge shows which of the four it is.
	item.draw_line(
		middle + direction * (radius - stroke),
		middle + direction * box.size.y * 0.56,
		ink,
		stroke * 2.6,
		true
	)
	var reach := radius * 0.42
	match label:
		"cross":
			item.draw_line(
				middle - Vector2(reach, reach),
				middle + Vector2(reach, reach),
				ink,
				stroke * 1.4,
				true
			)
			item.draw_line(
				middle - Vector2(reach, -reach),
				middle + Vector2(reach, -reach),
				ink,
				stroke * 1.4,
				true
			)
		"circle":
			item.draw_circle(middle, reach * 1.15, ink, false, stroke * 1.4, true)
		"square":
			item.draw_rect(
				Rect2(middle - Vector2(reach, reach), Vector2(reach, reach) * 2.0),
				ink,
				false,
				stroke * 1.4,
				true
			)
		"triangle":
			var points := PackedVector2Array()
			for index in 4:
				points.append(middle + Vector2.UP.rotated(index * TAU / 3.0) * reach * 1.3)
			item.draw_polyline(points, ink, stroke * 1.4, true)
		_:
			_write(item, middle, label, roundi(box.size.y * 0.52), ink)


## Shoulder buttons, triggers and the two small buttons in the middle.
func _paint_upper(item: CanvasItem, box: Rect2, ink: Color, back: Color) -> void:
	var stroke := _stroke(box)
	var high := box.size.y
	var inner := box.grow(-stroke / 2.0)
	var middle := box.get_center()
	var outline: PackedVector2Array
	if kind == Kind.TRIGGER:
		# Leans the way the finger pulls.
		var lean := high * 0.26
		outline = [
			Vector2(inner.position.x + lean, inner.position.y),
			Vector2(inner.end.x - lean, inner.position.y),
			Vector2(inner.end.x, inner.position.y + high * 0.42),
			Vector2(inner.end.x - high * 0.08, inner.end.y),
			Vector2(inner.position.x + high * 0.08, inner.end.y),
			Vector2(inner.position.x, inner.position.y + high * 0.42),
		]
		middle.y += high * 0.05
	else:
		var flat := high * (0.14 if kind == Kind.SHOULDER else 0.22)
		var slab := Rect2(inner.position + Vector2(0, flat), inner.size - Vector2(0, flat * 2.0))
		outline = _cut_corners(slab, high * 0.2)
	_plate(item, outline, ink, back, stroke)
	if kind != Kind.MENU:
		_write(item, middle, label, roundi(high * 0.46), ink)
		return
	var reach := high * 0.15
	if label == "start":
		for row: float in [-1.0, 0.0, 1.0]:
			var y := middle.y + row * reach * 0.8
			item.draw_line(
				Vector2(middle.x - reach, y), Vector2(middle.x + reach, y), ink, stroke, true
			)
	else:
		var sheet := Vector2(reach, reach) * 1.3
		item.draw_rect(Rect2(middle - sheet * 0.8, sheet), ink, false, stroke, true)
		item.draw_rect(Rect2(middle - sheet * 0.3, sheet), ink, true)


func _paint_stick(item: CanvasItem, box: Rect2, ink: Color, back: Color) -> void:
	var stroke := _stroke(box)
	var middle := box.get_center()
	var high := box.size.y
	var is_pressed := kind == Kind.STICK_PRESS
	item.draw_circle(middle, high * 0.36, back, true, -1.0, true)
	item.draw_circle(middle, high * 0.36, Color(ink, ink.a * 0.6), false, stroke * 0.8, true)
	var knob := middle + direction * high * 0.1
	item.draw_circle(knob, high * 0.25, ink if is_pressed else back, true, -1.0, true)
	item.draw_circle(knob, high * 0.25, ink, false, stroke, true)
	_write(item, knob, label, roundi(high * 0.36), _against(ink) if is_pressed else ink)
	if is_pressed:
		# Pressed straight down: two marks closing on the knob.
		_arrow(item, middle - Vector2(high * 0.5, 0), Vector2.RIGHT, high * 0.09, ink)
		_arrow(item, middle + Vector2(high * 0.5, 0), Vector2.LEFT, high * 0.09, ink)
	elif direction == Vector2.ZERO:
		_four_arrows(item, middle, high * 0.47, high * 0.075, ink)
	else:
		_arrow(item, middle + direction * high * 0.48, direction, high * 0.1, ink)


func _paint_cross(item: CanvasItem, box: Rect2, ink: Color, back: Color) -> void:
	var stroke := _stroke(box)
	var middle := box.get_center()
	var far := box.size.y * 0.45
	var near := box.size.y * 0.16
	var outline := PackedVector2Array()
	for turn in 4:
		var out := Vector2.UP.rotated(turn * PI / 2.0)
		var side := out.orthogonal()
		outline.append(middle + out * far + side * near)
		outline.append(middle + out * far - side * near)
		outline.append(middle + out * near - side * near)
	_plate(item, outline, ink, back, stroke)
	var across := direction.orthogonal() * near
	(
		item
		. draw_colored_polygon(
			[
				middle + direction * far + across,
				middle + direction * far - across,
				middle + direction * near * 0.9 - across,
				middle + direction * near * 0.9 + across,
			],
			ink
		)
	)


static func _plate(
	item: CanvasItem, outline: PackedVector2Array, ink: Color, back: Color, stroke: float
) -> void:
	item.draw_colored_polygon(outline, back)
	var closed := outline.duplicate()
	closed.append(outline[0])
	item.draw_polyline(closed, ink, stroke, true)


static func _four_arrows(
	item: CanvasItem, middle: Vector2, distance: float, size: float, ink: Color
) -> void:
	for turn in 4:
		var out := Vector2.UP.rotated(turn * PI / 2.0)
		_arrow(item, middle + out * distance, out, size, ink)


static func _arrow(item: CanvasItem, at: Vector2, out: Vector2, size: float, ink: Color) -> void:
	var side := out.orthogonal() * size
	var points: PackedVector2Array = [
		at + out * size * 0.8, at - out * size * 0.6 + side, at - out * size * 0.6 - side
	]
	item.draw_colored_polygon(points, ink)


## Writes [param text] centred on [param middle] by its capital height, not by its line height.
static func _write(item: CanvasItem, middle: Vector2, text: String, size: int, ink: Color) -> void:
	var font := Look.TEXT_STRONG
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var base := middle + Vector2(-wide / 2.0, size * 0.34)
	item.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


static func _cut_corners(box: Rect2, corner: float) -> PackedVector2Array:
	var from := box.position
	var to := box.end
	return [
		Vector2(from.x + corner, from.y),
		Vector2(to.x - corner, from.y),
		Vector2(to.x, from.y + corner),
		Vector2(to.x, to.y - corner),
		Vector2(to.x - corner, to.y),
		Vector2(from.x + corner, to.y),
		Vector2(from.x, to.y - corner),
		Vector2(from.x, from.y + corner),
	]


static func _capsule(box: Rect2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var radius := box.size.x / 2.0
	for step in 13:
		var angle := PI + PI * step / 12.0
		points.append(box.position + Vector2(radius, radius) + Vector2.from_angle(angle) * radius)
	for step in 13:
		var angle := PI * step / 12.0
		points.append(box.end - Vector2(radius, radius) + Vector2.from_angle(angle) * radius)
	return points


static func _stroke(box: Rect2) -> float:
	return maxf(box.size.y * _STROKE, 1.5)


static func _label_size(height: float) -> int:
	return roundi(height * 0.52)


static func _against(ink: Color) -> Color:
	return Color.BLACK if ink.get_luminance() > 0.4 else Color.WHITE
