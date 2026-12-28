extends GutTest
## Data that people edit by hand: catch slips here and not in the middle of a scene.


func test_every_chapter_has_a_title() -> void:
	for id in Game.chapter_ids():
		assert_ne(TextCatalogue.find("chapter.%s.title" % id), "", id)


func test_every_line_of_the_script_is_complete() -> void:
	var channels: Array[String] = ["spoken", "thought", "aether", "record", "hail"]
	var seen := {}
	for path in JsonFile.list(Speech.SCRIPT_FOLDER):
		for line: Dictionary in JsonFile.read_array(path):
			for field: String in ["id", "speaker", "text"]:
				assert_true(line.has(field) and not str(line[field]).is_empty(), str(line))
			assert_has(channels, line.get("channel", "spoken"), str(line["id"]))
			assert_false(seen.has(line["id"]), "twice: %s" % line["id"])
			seen[line["id"]] = true
	assert_true(true, "%d lines" % seen.size())


func test_every_tuning_file_loads() -> void:
	var folders: Array[String] = ["res://data/tuning"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for entry in ResourceLoader.list_directory(folder):
			if entry.ends_with("/"):
				folders.append(folder.path_join(entry.trim_suffix("/")))
			elif entry.ends_with(".tres"):
				assert_not_null(load(folder.path_join(entry)), entry)


func test_the_words_differ_as_the_story_needs() -> void:
	var folder := "res://data/tuning/word/"
	for kind: String in ["true", "mute", "hollow", "stumbling"]:
		var rhythm := load(folder + kind + ".tres") as WordRhythm
		assert_eq(rhythm.kind, StringName(kind))
		assert_eq(rhythm.beats.size(), rhythm.weights.size())
