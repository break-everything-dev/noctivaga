extends SceneTree
## Loads and starts every scene of the world and reports what fails: scripts, resources and
## shader code. Needs no screen and no render queue; run it before every commit.
##
## Usage: godot --headless --path . --script res://tools/world/godot/check_scenes.gd

const FOLDERS: Array[String] = [
	"res://src/world", "res://src/fx", "res://assets/regions", "res://tools/world"
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var broken := 0
	for path in _scenes():
		var scene := load(path) as PackedScene
		var node := scene.instantiate() if scene and scene.can_instantiate() else null
		if node == null:
			push_error("cannot open " + path)
			broken += 1
			continue
		root.add_child(node)
		await process_frame
		await process_frame
		print("ok  %s (%d nodes)" % [path, _count(node)])
		node.free()
	quit(1 if broken else 0)


func _scenes() -> PackedStringArray:
	var out := PackedStringArray()
	var open := FOLDERS.duplicate()
	while not open.is_empty():
		var folder: String = open.pop_back()
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "tscn":
				out.append(folder.path_join(file))
		for sub in DirAccess.get_directories_at(folder):
			open.append(folder.path_join(sub))
	out.sort()
	return out


func _count(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += _count(child)
	return total
