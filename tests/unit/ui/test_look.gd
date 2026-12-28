extends GutTest
## Both themes keep their promises about contrast, and drawing text never leaves its room.

const THEMES: Array[String] = ["res://assets/ui/night.tres", "res://assets/ui/vellum.tres"]
const TEXT_COLORS: Array[StringName] = [&"text", &"text_quiet", &"ember_text", &"alarm", &"aether"]


func test_text_has_enough_contrast_on_every_ground() -> void:
	for path in THEMES:
		var colors := (load(path) as UiPalette).colors()
		for ground: StringName in [&"ground", &"ground_deep"]:
			for id in TEXT_COLORS:
				var found := UiPalette.contrast(colors[id], colors[ground])
				assert_gt(found, 4.5, "%s: %s on %s" % [path.get_file(), id, ground])


func test_marks_have_enough_contrast() -> void:
	for path in THEMES:
		var colors := (load(path) as UiPalette).colors()
		for ground: StringName in [&"ground", &"ground_deep"]:
			for id: StringName in [&"line_strong", &"ember"]:
				var found := UiPalette.contrast(colors[id], colors[ground])
				assert_gt(found, 3.0, "%s: %s on %s" % [path.get_file(), id, ground])


func test_both_themes_have_the_same_styles() -> void:
	var night := Look.night()
	var vellum := Look.vellum()
	assert_eq(night.get_type_list(), vellum.get_type_list())
	assert_eq(night.get_color_list(Look.PALETTE), vellum.get_color_list(Look.PALETTE))


func test_long_titles_shrink_but_stay_readable() -> void:
	assert_eq(Look.fitting_size(Look.DISPLAY, "Leave", 42, 400.0), 42)
	var long := "Return to the last fire you rested by, wherever that may have been"
	var size := Look.fitting_size(Look.DISPLAY, long, 104, 1000.0)
	assert_between(size, Look.SMALL, 103)
	assert_lt(Look.DISPLAY.get_string_size(long, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, 1001.0)
	assert_eq(Look.fitting_size(Look.DISPLAY, long, 42, 10.0), Look.SMALL)


func test_the_theme_follows_the_setting() -> void:
	Settings.set_value(&"interface.theme", "vellum")
	assert_eq(Look.chosen(), Look.vellum())
	Settings.set_value(&"interface.theme", "night")
	assert_eq(Look.chosen(), Look.night())
	Settings.reset()
