extends SceneTree
## Writes the licences that have to travel with a build into a folder: those of the fonts, that of
## the engine, and those of everything the engine contains, as this very engine reports them.
##
##   godot --headless --path . --script res://tools/release/write_licences.gd -- OUT_DIR

const _FONTS := "res://assets/fonts"
const _RULE := "\n\n----------------------------------------------------------------\n\n"


func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	for file in DirAccess.get_files_at(_FONTS):
		if file.ends_with("_OFL.txt"):
			_write(out.path_join(file), FileAccess.get_file_as_string(_FONTS.path_join(file)))
	_write(out.path_join("godot_engine.txt"), _engine())
	quit()


func _engine() -> String:
	var version := Engine.get_version_info()["string"] as String
	var pages := PackedStringArray(
		["Noctivaga runs on the Godot Engine %s.\n\n%s" % [version, Engine.get_license_text()]]
	)
	var parts := PackedStringArray(["The engine contains:"])
	for component in Engine.get_copyright_info():
		for part: Dictionary in component["parts"] as Array:
			var holders := "\n    (c) ".join(part["copyright"] as PackedStringArray)
			parts.append(
				"%s\n    (c) %s\n    Licence: %s" % [component["name"], holders, part["license"]]
			)
	pages.append("\n\n".join(parts))
	var texts := Engine.get_license_info()
	for title: String in texts:
		pages.append("%s\n\n%s" % [title, texts[title]])
	return _RULE.join(pages) + "\n"


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Cannot write %s" % path)
		quit(1)
		return
	file.store_string(text)
