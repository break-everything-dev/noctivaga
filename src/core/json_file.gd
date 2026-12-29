class_name JsonFile
extends RefCounted
## Reads JSON with useful complaints. Data files are edited by hand, so a mistake
## must name the file and the line instead of surfacing as a null somewhere else.


static func read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("Missing data file: %s" % path)
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s:%d: %s" % [path, json.get_error_line() + 1, json.get_error_message()])
		return null
	return json.data


static func read_array(path: String) -> Array:
	var data: Variant = read(path)
	return data if data is Array else []


static func read_dictionary(path: String) -> Dictionary:
	var data: Variant = read(path)
	return data if data is Dictionary else {}


## Paths of all JSON files directly inside [param folder], in name order.
static func list(folder: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with(".json"):
			paths.append(folder.path_join(file))
	return paths
