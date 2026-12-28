extends GutTest


func before_each() -> void:
	SaveGame.wipe()


func after_all() -> void:
	SaveGame.wipe()


func test_remembers_where_he_is() -> void:
	assert_false(SaveGame.has_progress())
	SaveGame.write(&"road", &"circle", {"bridge_open": true})
	assert_true(SaveGame.has_progress())
	var progress := SaveGame.read()
	assert_eq(progress["checkpoint"], "road")
	assert_eq(progress["state"], {"bridge_open": true})
	assert_true(SaveGame.has_chapter(&"circle"))


func test_the_file_can_be_read_back() -> void:
	SaveGame.write(&"road", &"circle", {"count": 3})
	SaveGame.unlock_record(&"watchers")
	var copy: Node = load("res://src/autoload/save_game.gd").new()
	add_child_autofree(copy)
	assert_true(copy.has_record(&"watchers"))
	assert_eq(copy.read()["checkpoint"], "road")


func test_a_broken_file_falls_back_to_the_backup() -> void:
	SaveGame.write(&"first", &"circle")
	SaveGame.write(&"second", &"circle")
	var file := FileAccess.open(SaveGame.PATH, FileAccess.WRITE)
	file.store_string("{ half a fi")
	file.close()
	var copy: Node = load("res://src/autoload/save_game.gd").new()
	add_child_autofree(copy)
	assert_eq(copy.read()["checkpoint"], "first")


func test_a_new_journey_keeps_what_was_found() -> void:
	SaveGame.write(&"road", &"circle")
	SaveGame.unlock_record(&"watchers")
	SaveGame.start_over()
	assert_false(SaveGame.has_progress())
	assert_true(SaveGame.has_record(&"watchers"))
	assert_true(SaveGame.has_chapter(&"circle"))


func test_a_record_is_unlocked_once() -> void:
	assert_true(SaveGame.unlock_record(&"watchers"))
	assert_false(SaveGame.unlock_record(&"watchers"))
