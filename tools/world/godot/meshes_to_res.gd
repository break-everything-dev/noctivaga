extends SceneTree
## Turns the .glb files that the Python generators write into game meshes with LODs.
##
## Usage: godot --headless --path . --script res://tools/world/godot/meshes_to_res.gd \
##   -- IN_DIR OUT_RES_DIR [name ...]
##
## Meshes are saved as plain .res files, because a MultiMesh can only point at a
## mesh that is a file of its own. If OUT_RES_DIR/materials/<name>.tres exists it
## becomes the surface material; names ending in _far share the near material.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- IN_DIR OUT_RES_DIR [name ...]")
		quit(1)
		return
	var in_dir := args[0]
	var out_dir := args[1]
	var only := args.slice(2)
	for file in DirAccess.get_files_at(in_dir):
		var mesh_name := file.get_basename()
		if file.get_extension() != "glb" or (not only.is_empty() and mesh_name not in only):
			continue
		_convert(in_dir.path_join(file), out_dir, mesh_name)
	quit()


func _convert(path: String, out_dir: String, mesh_name: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("cannot read " + path)
		return
	var root := document.generate_scene(state)
	var found := root.find_children("*", "MeshInstance3D", true, false)
	if found.is_empty():
		found = root.find_children("*", "ImporterMeshInstance3D", true, false)
	var source: Mesh = found[0].mesh if found[0] is MeshInstance3D else found[0].mesh.get_mesh()
	var builder := ImporterMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		if arrays[Mesh.ARRAY_TANGENT] == null:
			tool.generate_tangents()
		builder.add_surface(
			Mesh.PRIMITIVE_TRIANGLES,
			tool.commit_to_arrays(),
			[],
			{},
			null,
			"",
			Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		)
	# Leaf cards fall apart when collapsed; they get a hand-made _far mesh instead. The Redoubts
	# carry their windows in UV, and are always far away.
	if not ["moss_bush", "grass", "elm", "hedge", "flower", "redoubt", "house"].any(
		func(s: String) -> bool: return s in mesh_name
	):
		builder.generate_lods(25.0, 60.0, [])
	var mesh := builder.get_mesh()
	mesh.resource_name = mesh_name
	var material_path := out_dir.path_join("materials/%s.tres" % mesh_name.trim_suffix("_far"))
	if ResourceLoader.exists(material_path):
		for surface in mesh.get_surface_count():
			mesh.surface_set_material(surface, load(material_path))
	var target := out_dir.path_join(mesh_name + ".res")
	var error := ResourceSaver.save(mesh, target, ResourceSaver.FLAG_COMPRESS)
	print(
		(
			"%s: %s %d vertices, size %s"
			% [error_string(error), target, _vertices(mesh), mesh.get_aabb().size]
		)
	)
	root.free()


func _vertices(mesh: Mesh) -> int:
	var total := 0
	for surface in mesh.get_surface_count():
		total += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total
