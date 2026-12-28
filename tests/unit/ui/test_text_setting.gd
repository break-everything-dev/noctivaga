extends GutTest
## Breaking lines, paging subtitles, and setting keys into text.


func _widths(count: int, wide: float) -> PackedFloat32Array:
	var widths := PackedFloat32Array()
	widths.resize(count)
	widths.fill(wide)
	return widths


func test_lines_are_filled_up_to_the_limit() -> void:
	var lines := LineBreaker.fill(_widths(7, 10.0), 2.0, 34.0)
	assert_eq(lines, [Vector2i(0, 3), Vector2i(3, 6), Vector2i(6, 7)] as Array[Vector2i])


func test_a_word_that_is_too_long_still_gets_a_line() -> void:
	var lines := LineBreaker.fill([10.0, 90.0, 10.0], 2.0, 34.0)
	assert_eq(lines.size(), 3)


func test_balanced_lines_leave_no_widow() -> void:
	var widths := _widths(7, 10.0)
	var lines := LineBreaker.balance(widths, 2.0, 72.0)
	assert_eq(lines.size(), 2)
	assert_between(lines[0].y - lines[0].x, 3, 4)


func test_a_page_never_has_more_than_two_lines() -> void:
	var text := " ".join(
		PackedStringArray(range(80).map(func(n: int) -> String: return "word%d" % n))
	)
	var pages := SubtitlePager.paginate(text, Look.TEXT, 33, 700.0)
	assert_gt(pages.size(), 3)
	var joined := PackedStringArray()
	for page in pages:
		assert_lte(page.size(), 2)
		joined.append(" ".join(page))
		for line in page:
			var wide := Look.TEXT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 33).x
			assert_lte(wide, 700.0)
	assert_eq(" ".join(joined), text, "Nothing is lost")


func test_pages_end_where_a_sentence_rests() -> void:
	var text := (
		"She died first. Then I did. The sun took longer than we had been led to expect. "
		+ "Nobody was left to be sorry about it, and so nobody was."
	)
	var pages := SubtitlePager.paginate(text, Look.TEXT, 33, 700.0)
	assert_eq(pages.size(), 2)
	assert_true(pages[0][-1].ends_with("."), pages[0][-1])


func test_page_times_add_up_to_the_voice() -> void:
	var pages: Array[PackedStringArray] = [["aaaaaaaaaa"], ["aaaaa", "aaaaa"], ["aaaaa"]]
	var timings := SubtitlePager.timings(pages, 10.0)
	assert_almost_eq(timings[0], 4.0, 0.001)
	assert_almost_eq(timings[1], 4.0, 0.001)
	assert_almost_eq(timings[2], 2.0, 0.001)


func test_every_text_of_the_interface_shows_known_actions() -> void:
	for path in JsonFile.list(TextCatalogue.FOLDER):
		var texts := JsonFile.read_dictionary(path)
		for id: String in texts:
			if not (id.begins_with("prompt.") or id.begins_with("tutorial.")):
				continue
			for action in PromptText.actions_in(texts[id] as String):
				for pad: bool in [false, true]:
					assert_gt(Glyph.for_action(action, pad).size(), 0, "%s: %s" % [id, action])
