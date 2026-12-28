extends GutTest
## Automated runs must look the same on every machine and leave no trace on it.


func test_an_automated_run_ignores_and_keeps_the_players_files() -> void:
	var line := CommandLine.current()
	line.shots = "some.json"
	var file := ConfigFile.new()
	file.set_value("video", "field_of_view", 79.0)
	file.save(Settings.PATH)
	var settings: Node = (Settings.get_script() as GDScript).new()
	add_child_autofree(settings)
	line.shots = ""
	assert_eq(settings.get_value(&"video.field_of_view"), 52.0)
	settings.set_value(&"video.field_of_view", 60.0)
	await wait_process_frames(3)
	file.load(Settings.PATH)
	assert_eq(file.get_value("video", "field_of_view"), 79.0)
	DirAccess.remove_absolute(Settings.PATH)
	settings.reset()
