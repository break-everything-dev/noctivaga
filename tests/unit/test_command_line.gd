extends GutTest


func _parse(text: String) -> CommandLine:
	return CommandLine.new(text.split(" ", false))


func test_reads_values_in_both_styles() -> void:
	var line := _parse("--chapter=circle --checkpoint road --set video.preset=low")
	assert_eq(line.chapter, &"circle")
	assert_eq(line.checkpoint, &"road")
	assert_eq(line.settings[&"video.preset"], "low")
	assert_eq(line.errors.size(), 0)


func test_set_may_be_repeated_and_hold_equal_signs() -> void:
	var line := _parse("--set a.b=1 --set bind.call=key:=")
	assert_eq(line.settings.size(), 2)
	assert_eq(line.settings[&"bind.call"], "key:=")


func test_complains_in_plain_words() -> void:
	assert_eq(_parse("--chaptre=x").errors.size(), 1)
	assert_eq(_parse("--chapter").errors.size(), 1)
	assert_eq(_parse("--set nonsense").errors.size(), 1)


func test_knows_which_runs_are_automated() -> void:
	assert_true(_parse("--autoplay").is_automated())
	assert_true(_parse("--shots=a.json --out=b").is_automated())
	assert_false(_parse("--chapter=house").is_automated())


func test_film_takes_a_spacing_and_a_stretch() -> void:
	var line := _parse("--autoplay --watch --film=2.5,40,70 --out=b --manner=runner")
	assert_eq(line.film, PackedFloat64Array([2.5, 40.0, 70.0]))
	assert_eq(line.manner, &"runner")
	assert_true(line.has_flag("watch"))


func test_the_help_names_every_option() -> void:
	var help := FileAccess.get_file_as_string(CommandLine.HELP)
	for option in CommandLine.FLAGS + CommandLine.VALUES:
		assert_string_contains(help, "--%s" % option)
