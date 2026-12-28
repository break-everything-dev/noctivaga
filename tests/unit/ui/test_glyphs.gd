extends GutTest
## Every key and button can be drawn, measured and named, on every kind of pad.


func after_each() -> void:
	InputWatch.family = InputWatch.Family.LETTERS
	InputWatch.is_pad = false


func test_pads_are_told_apart_by_name() -> void:
	assert_eq(InputWatch.family_of("Xbox Series Controller"), InputWatch.Family.LETTERS)
	assert_eq(InputWatch.family_of("Sony DualSense"), InputWatch.Family.SHAPES)
	assert_eq(InputWatch.family_of("Nintendo Switch Pro Controller"), InputWatch.Family.SWAPPED)
	assert_eq(InputWatch.family_of(""), InputWatch.Family.LETTERS)


func test_every_bindable_event_has_a_glyph_with_a_name() -> void:
	var parts: PackedStringArray = ["key:W", "key:Space", "key:Up", "key:F5", "axis:right_y+"]
	for button: String in ["left", "right", "middle", "wheel_up", "wheel_down", "back", "forward"]:
		parts.append("mouse:" + button)
	for button: String in [
		"south",
		"east",
		"west",
		"north",
		"back",
		"start",
		"left_stick",
		"right_stick",
		"left_shoulder",
		"right_shoulder",
		"up",
		"down",
		"left",
		"right"
	]:
		parts.append("pad:" + button)
	parts.append_array(["axis:left_x-", "axis:left_trigger+", "axis:right_trigger+"])
	for style: InputWatch.Family in InputWatch.Family.values():
		InputWatch.family = style
		for part in parts:
			var glyph := Glyph.from_event(InputBindings.event_from_text(part))
			assert_gt(glyph.width(40.0), 10.0, part)
			assert_ne(glyph.spoken(), "", part)
			assert_false(glyph.spoken().contains("input."), "%s has no name" % part)


func test_a_stick_replaces_four_directions() -> void:
	var moves := Glyph.for_action(&"move", true)
	assert_eq(moves.size(), 1)
	assert_eq(moves[0].kind, Glyph.Kind.STICK)
	assert_eq(Glyph.for_action(&"move", false).size(), 4)
	assert_eq(Glyph.for_action(&"look", false)[0].kind, Glyph.Kind.MOUSE_MOVE)


func test_face_buttons_follow_the_pad() -> void:
	var south := InputBindings.event_from_text("pad:south")
	InputWatch.family = InputWatch.Family.LETTERS
	assert_eq(Glyph.from_event(south).label, "A")
	InputWatch.family = InputWatch.Family.SWAPPED
	assert_eq(Glyph.from_event(south).label, "B")
	InputWatch.family = InputWatch.Family.SHAPES
	assert_eq(Glyph.from_event(south).label, "cross")
