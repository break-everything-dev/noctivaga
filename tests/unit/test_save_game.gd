extends GutTest

const SCRIPT := preload("res://src/autoload/save_game.gd")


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
	var copy: Node = SCRIPT.new()
	add_child_autofree(copy)
	assert_true(copy.has_record(&"watchers"))
	assert_eq(copy.read()["checkpoint"], "road")


func _damage(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{ half a fi")


func test_a_broken_file_falls_back_to_the_backup_and_is_set_aside() -> void:
	SaveGame.write(&"first", &"circle")
	SaveGame.write(&"second", &"circle")
	_damage(SaveGame.PATH)
	var copy: Node = SCRIPT.new()
	add_child_autofree(copy)
	assert_eq(copy.read()["checkpoint"], "first")
	assert_false(copy.is_unreadable, "the backup was good, so there is nothing to tell")
	var aside := SaveGame.PATH.replace(".json", SaveGame.UNREADABLE)
	assert_true(FileAccess.file_exists(aside), "nothing is deleted")
	DirAccess.remove_absolute(aside)


func test_the_player_is_told_when_nothing_could_be_read() -> void:
	SaveGame.write(&"first", &"circle")
	SaveGame.write(&"second", &"circle")
	for path: String in [SaveGame.PATH, SaveGame.BACKUP]:
		_damage(path)
	var copy: Node = SCRIPT.new()
	add_child_autofree(copy)
	assert_false(copy.has_progress())
	assert_true(copy.is_unreadable)
	for path: String in [SaveGame.PATH, SaveGame.BACKUP]:
		var aside := path.replace(".json", SaveGame.UNREADABLE)
		assert_true(FileAccess.file_exists(aside), "nothing is deleted")
		DirAccess.remove_absolute(aside)


func test_a_damaged_file_never_replaces_a_good_backup() -> void:
	SaveGame.write(&"first", &"circle")
	SaveGame.write(&"second", &"circle")
	_damage(SaveGame.PATH)
	SaveGame.write(&"third", &"circle")
	assert_eq(JsonFile.read_dictionary(SaveGame.BACKUP)["checkpoint"], "first")
	assert_eq(JsonFile.read_dictionary(SaveGame.PATH)["checkpoint"], "third")


func test_a_failed_write_is_told_once_and_spoils_nothing() -> void:
	SaveGame.write(&"first", &"circle")
	watch_signals(Events)
	# A folder in the way of the temporary file stands in for a full disk.
	DirAccess.make_dir_absolute(SaveGame.PATH + ".tmp")
	SaveGame.write(&"second", &"circle")
	SaveGame.write(&"third", &"circle")
	DirAccess.remove_absolute(SaveGame.PATH + ".tmp")
	assert_signal_emit_count(Events, "trouble_met", 1)
	assert_false(SaveGame.is_safe)
	assert_eq(JsonFile.read_dictionary(SaveGame.PATH)["checkpoint"], "first")
	SaveGame.write(&"fourth", &"circle")
	assert_true(SaveGame.is_safe)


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
