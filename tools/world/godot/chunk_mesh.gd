extends SceneTree
## Makes the one grid that every terrain chunk of every region shares: 64 x 64 m, one vertex per
## metre, four coarser index lists as LODs, and a skirt that hides the seams between them.
##
## Usage: godot --headless --path . --script res://tools/world/godot/chunk_mesh.gd

const SIZE := 64
const TARGET := "res://assets/models/terrain/chunk_64.res"
## Step in metres to the height error, in metres, that it may cause. Godot picks the LOD by
## how many pixels that error would cover.
const LODS: Dictionary[int, float] = {2: 0.07, 4: 0.26, 8: 0.8, 16: 2.2}


func _init() -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for z in SIZE + 1:
		for x in SIZE + 1:
			points.append(Vector3(x, 0.0, z))
			colours.append(Color(0, 0, 0))
	# The skirt repeats the rim, in the order north, south, west, east.
	for side in 4:
		for i in SIZE + 1:
			points.append(_rim(side, i))
			colours.append(Color(1, 0, 0))
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = _indices(1)
	var lods := {}
	for step: int in LODS:
		lods[LODS[step]] = _indices(step)
	var mesh := ArrayMesh.new()
	mesh.resource_name = "chunk_64"
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET.get_base_dir()))
	print(error_string(ResourceSaver.save(mesh, TARGET, ResourceSaver.FLAG_COMPRESS)), " ", TARGET)
	quit()


func _rim(side: int, i: int) -> Vector3:
	match side:
		0:
			return Vector3(i, 0, 0)
		1:
			return Vector3(i, 0, SIZE)
		2:
			return Vector3(0, 0, i)
	return Vector3(SIZE, 0, i)


func _top(side: int, i: int) -> int:
	var at := _rim(side, i)
	return int(at.z) * (SIZE + 1) + int(at.x)


func _indices(step: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var row := SIZE + 1
	for z in range(0, SIZE, step):
		for x in range(0, SIZE, step):
			var a := z * row + x
			var b := a + step
			var c := a + step * row
			var d := c + step
			# Alternate the diagonal so that ridges do not grow a grain.
			if ((x + z) / step) % 2 == 0:
				out.append_array([a, b, c, b, d, c])
			else:
				out.append_array([a, d, c, a, b, d])
	var skirt := row * row
	for side in 4:
		for i in range(0, SIZE, step):
			var a := _top(side, i)
			var b := _top(side, i + step)
			var c := skirt + side * row + i
			var d := c + step
			if side == 0 or side == 3:
				out.append_array([a, c, b, b, c, d])
			else:
				out.append_array([a, b, c, b, d, c])
	return out
