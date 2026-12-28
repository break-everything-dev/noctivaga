class_name Captions
extends Control
## Sounds in words, each with a needle that turns to where the sound comes from.

const _MOST := 3
const _STAY := 3.2
const _FADE := 0.35
const _FONT_SIZE := 26
const _DIAL := 15.0
const _ROOM_FOR_PROMPT := 84.0


class Caption:
	var text := ""
	var at: Variant
	var age := 0.0
	var direction_id := &""


var _captions: Array[Caption] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	Events.captioned.connect(add)
	(get_parent() as Control).resized.connect(_place)
	Settings.changed.connect(func(_key: StringName, _value: Variant) -> void: _place())
	_place()
	Events.chapter_started.connect(func(_id: StringName) -> void: _captions.clear())


func _process(delta: float) -> void:
	for caption: Caption in _captions.duplicate():
		caption.age += delta
		if caption.age > _STAY:
			_captions.erase(caption)
	visible = not _captions.is_empty()
	if visible:
		queue_redraw()


## Adds a sound. The same sound again only stays longer, so that a pack does not fill the screen.
func add(text: String, at: Variant) -> void:
	if not Settings.get_value(&"interface.captions"):
		return
	var caption := Caption.new()
	for known in _captions:
		if known.text == text:
			caption = known
	caption.text = text
	caption.at = (at as Node3D).global_position if at is Node3D else at
	caption.age = minf(caption.age, _FADE)
	var camera := get_viewport().get_camera_3d()
	if caption.at is Vector3 and camera != null:
		caption.direction_id = ScreenCompass.direction_id(camera, caption.at as Vector3)
	if caption not in _captions:
		_captions.append(caption)
	if _captions.size() > _MOST:
		_captions.pop_front()


## What is written now, for tests.
func texts() -> PackedStringArray:
	var found := PackedStringArray()
	for caption in _captions:
		found.append(_wording(caption))
	return found


func _draw() -> void:
	var font_size := maxi(
		roundi(_FONT_SIZE * (Settings.get_value(&"interface.subtitle_size") as float)), Look.SMALL
	)
	var base := size.y
	for index in range(_captions.size() - 1, -1, -1):
		var caption := _captions[index]
		var strength := (
			clampf(caption.age / _FADE, 0.0, 1.0) * clampf((_STAY - caption.age) / _FADE, 0.0, 1.0)
		)
		base -= _draw_caption(caption, base, font_size, strength)


## Draws upwards from [param base] and returns the height used.
func _draw_caption(caption: Caption, base: float, font_size: int, strength: float) -> float:
	var text := _wording(caption)
	var limit := size.x - _DIAL * 4.0
	var box := Look.TEXT.get_multiline_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, limit, font_size
	)
	var plate := Rect2(0.0, base - box.y - 10.0, box.x + _DIAL * 4.0, box.y + 10.0)
	var backing := Settings.get_value(&"interface.subtitle_background") as float
	_draw_plate(plate, backing * strength)
	var ink := Look.color(self, &"text")
	ink.a *= strength
	var middle := Vector2(_DIAL * 1.5, plate.position.y + 5.0 + font_size * 0.66)
	if caption.at is Vector3:
		_draw_needle(caption.at as Vector3, middle, ink)
	else:
		draw_circle(middle, 3.5, ink, true, -1.0, true)
	var from := Vector2(_DIAL * 3.2, plate.position.y + 5.0 + Look.TEXT.get_ascent(font_size))
	draw_multiline_string_outline(
		Look.TEXT,
		from,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		limit,
		font_size,
		-1,
		5,
		Color(0, 0, 0, 0.8 * strength)
	)
	draw_multiline_string(
		Look.TEXT, from, text, HORIZONTAL_ALIGNMENT_LEFT, limit, font_size, -1, ink
	)
	return plate.size.y + 8.0


func _draw_plate(box: Rect2, dark: float) -> void:
	var tint := Color(0, 0, 0, dark)
	var clear := Color(tint, 0.0)
	draw_rect(box, tint)
	for edge: Vector2 in [Vector2(box.position.x, -30.0), Vector2(box.end.x, 90.0)]:
		draw_polygon(
			[
				Vector2(edge.x, box.position.y),
				Vector2(edge.x + edge.y, box.position.y),
				Vector2(edge.x + edge.y, box.end.y),
				Vector2(edge.x, box.end.y),
			],
			[tint, clear, clear, tint]
		)


## A small compass: up is ahead.
func _draw_needle(at: Vector3, middle: Vector2, ink: Color) -> void:
	draw_circle(middle, _DIAL, Color(ink, ink.a * 0.45), false, 1.5, true)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var seen := camera.global_transform.affine_inverse() * at
	var out := Vector2(seen.x, seen.z).normalized()
	var side := out.orthogonal() * 5.5
	draw_colored_polygon(
		[middle + out * _DIAL, middle - out * 5.0 + side, middle - out * 5.0 - side], ink
	)


## Its lower edge stays above the prompts, which stay above the subtitles.
func _place() -> void:
	var high := (get_parent() as Control).size.y
	var lowest := high * Hud.WORDS_END - Subtitles.most_room() - _ROOM_FOR_PROMPT
	anchor_bottom = minf(high * 0.64, lowest) / maxf(high, 1.0)


func _wording(caption: Caption) -> String:
	if caption.direction_id == &"":
		return caption.text
	return tr(&"caption.directed").format(
		{"sound": caption.text, "direction": tr(caption.direction_id)}
	)
