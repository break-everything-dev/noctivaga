extends Node
## Where the game starts: does what the command line asks, or shows the title.
##
## This is the one place that knows both the game and its interface and puts them together.

const INTERFACE := "res://src/ui/interface.tscn"


func _ready() -> void:
	if ResourceLoader.exists(INTERFACE):
		add_child((load(INTERFACE) as PackedScene).instantiate())
	var line := CommandLine.current()
	if not line.errors.is_empty():
		printerr("\n".join(line.errors))
		get_tree().quit(2)
		return
	if _answer_questions(line):
		get_tree().quit()
		return
	if not _change_settings(line):
		get_tree().quit(2)
		return
	_start.call_deferred(line)


## Options that only print or tidy something. Returns true if there was one.
func _answer_questions(line: CommandLine) -> bool:
	var answered := true
	if line.has_flag("help"):
		print(FileAccess.get_file_as_string(CommandLine.HELP))
	elif line.has_flag("version"):
		print(ProjectSettings.get_setting("application/config/version"))
	elif line.has_flag("list-settings"):
		_print_settings()
	else:
		answered = false
	if line.has_flag("reset-settings"):
		Settings.reset()
		print("Settings are back to their defaults.")
	if line.has_flag("wipe-progress"):
		SaveGame.wipe()
		print("Progress deleted.")
	return answered


func _change_settings(line: CommandLine) -> bool:
	for key in line.settings:
		if not Settings.set_value(key, line.settings[key]):
			printerr("Cannot set %s to '%s'. See --list-settings." % [key, line.settings[key]])
			return false
	return true


func _start(line: CommandLine) -> void:
	if not line.shots.is_empty():
		add_child(StillCapture.new())
	elif line.has_flag("autoplay"):
		add_child(Autopilot.new())
		if not line.film.is_empty() and not line.out.is_empty():
			add_child(FilmCrew.new())
		if line.movie.size() == 2:
			add_child(MovieCrew.new())
	elif line.chapter != &"":
		Game.goto_chapter(line.chapter, line.checkpoint)
	else:
		Game.show_title()


func _print_settings() -> void:
	for spec in Settings.describe():
		var allowed := ""
		match spec["type"]:
			"enum":
				allowed = " (%s)" % ", ".join(PackedStringArray(spec["options"] as Array))
			"int", "float":
				allowed = " (%s to %s)" % [spec["min"], spec["max"]]
		var value := str(Settings.get_value(spec["key"] as StringName))
		print("%s = %s%s\n    %s. %s" % [spec["key"], value, allowed, spec["label"], spec["text"]])
