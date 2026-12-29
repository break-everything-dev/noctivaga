extends GutTest


func after_each() -> void:
	Settings.reset()


func test_every_setting_is_described_completely() -> void:
	for spec in Settings.describe():
		for field: String in ["key", "category", "type", "default", "label", "text"]:
			assert_has(spec, field, str(spec["key"]))
		if spec["type"] in ["int", "float"]:
			assert_between(spec["default"] as float, spec["min"] as float, spec["max"] as float)
		if spec["type"] == "enum":
			assert_has(spec["options"], spec["default"])


func test_values_are_cleaned() -> void:
	assert_true(Settings.set_value(&"audio.music", 7.0))
	assert_eq(Settings.get_value(&"audio.music"), 1.0, "clamped")
	assert_true(Settings.set_value(&"game.invulnerable", "on"))
	assert_eq(Settings.get_value(&"game.invulnerable"), true, "text from the command line")
	assert_false(Settings.set_value(&"game.difficulty", "nightmare"))
	assert_false(Settings.set_value(&"no.such", 1))


func test_changes_are_announced_once() -> void:
	watch_signals(Settings)
	Settings.set_value(&"game.classic_hud", true)
	Settings.set_value(&"game.classic_hud", true)
	assert_signal_emit_count(Settings, "changed", 1)


func test_sound_buses_follow() -> void:
	Settings.set_value(&"audio.music", 0.5)
	var bus := AudioServer.get_bus_index(&"Music")
	assert_almost_eq(AudioServer.get_bus_volume_linear(bus), 0.5, 0.01)


func test_every_action_can_be_bound_again() -> void:
	Settings.set_value(&"bind.dodge", "key:K, pad:north")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_K
	assert_true(InputMap.event_is_action(event, &"dodge"))
	event.physical_keycode = KEY_SPACE
	assert_false(InputMap.event_is_action(event, &"dodge"))
	for spec in Settings.describe():
		if spec["type"] == "binding":
			assert_true(InputMap.has_action(String(spec["key"]).trim_prefix("bind.")))


func test_binding_text_survives_the_round_trip() -> void:
	for text: String in ["key:W", "mouse:left", "pad:south", "axis:left_y-", "axis:right_trigger+"]:
		assert_eq(InputBindings.to_text(InputBindings.from_text(text)), text)
	assert_eq(InputBindings.from_text("key:Nonsense, foo:bar").size(), 0)


func test_a_mistyped_binding_is_refused_whole() -> void:
	var before: String = Settings.get_value(&"bind.dodge")
	assert_false(Settings.set_value(&"bind.dodge", "key:K, padd:north"))
	assert_eq(Settings.get_value(&"bind.dodge"), before)
	assert_true(Settings.set_value(&"bind.dodge", ""), "but it may be cleared")
