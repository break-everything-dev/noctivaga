extends SceneTree
## Bakes the people who stand in the first row on the Last Road: real faces and hands of the
## characters we have, on robes made here. They stand still, so they need no bones.
##
## Usage: godot --headless --path . --script res://tools/levels/bake_mourners.gd
##
## Writes assets/models/last_road/mourners/: hold, lift, point_l, point_r (surface 0 cloth, 1 hands),
## hood, helmet, and one head for every source. Everything faces +Z and stands at the origin.

const OUT := "res://assets/models/last_road/mourners/"
const MODEL := "res://assets/models/%s/%s.glb"
## Whose heads, and from which moment of which clip.
const HEADS := {"youth": ["wake", 3.0], "monstruwacan": ["idle", 1.0], "naani": ["idle", 1.0]}
## The bones of a head, see docs/ASSETS.md.
const FACE: Array[String] = [
	"head", "neck_01", "eyelid", "lidlow", "eye_", "jaw", "mouth", "cheek", "brow"
]
const NECK := Vector3(0.0, 1.47, 0.0)
const SIDES := 44

var _cloth := SurfaceTool.new()
var _hands := SurfaceTool.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for source: String in HEADS:
		var clip: Array = HEADS[source]
		var head := await _cut(source, clip[0], clip[1], FACE, "neck_01")
		_save(head, "head_%s" % source)
	var closed := await _cut("naani", "lie", 0.5, _hand_parts("_r"), "wrist_r", "lowerarm_r")
	var pointing := await _cut("naani", "point", 0.9, _hand_parts("_r"), "wrist_r", "lowerarm_r")
	_body("hold", closed, closed, Vector3(0.05, 1.20, 0.27), Vector3(-0.05, 1.18, 0.27))
	_body("point_r", pointing, closed, Vector3(0.74, 1.42, 0.20), Vector3(-0.05, 1.18, 0.26))
	_body("point_l", closed, pointing, Vector3(0.05, 1.18, 0.26), Vector3(-0.74, 1.42, 0.20))
	_body("lift", closed, closed, Vector3(0.17, 1.72, 0.20), Vector3(-0.17, 1.72, 0.20))
	_hood()
	_save(await _cut("watchman", "idle", 1.0, ["head"], "head"), "helmet")
	quit()


func _hand_parts(side: String) -> Array[String]:
	var parts: Array[String] = []
	for part: String in ["hand", "wrist", "thumb_01", "thumb_02", "thumb_03"]:
		parts.append(part + side)
	for finger: String in ["index", "middle", "ring", "pinky"]:
		for joint in range(1, 4):
			parts.append("%s_0%d%s" % [finger, joint, side])
	return parts


## A piece of a posed body as a still mesh, with [param at] in the origin. If [param from] is given,
## the piece is turned so that the line from there to [param at] runs along +Z.
func _cut(
	source: String, clip: String, time: float, parts: Array, at: String, from: String = ""
) -> Mesh:
	var body := (load(MODEL % [source, source]) as PackedScene).instantiate() as Node3D
	root.add_child(body)
	var clips := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	clips.play(clip)
	clips.seek(time, true)
	await process_frame
	var bones := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var origin := bones.get_bone_global_pose(bones.find_bone(at)).origin
	var turn := Transform3D(Basis.IDENTITY, -origin)
	if from != "":
		var way := origin - bones.get_bone_global_pose(bones.find_bone(from)).origin
		turn = Transform3D(Basis.looking_at(way, Vector3.UP, true).inverse(), Vector3.ZERO) * turn
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for node in bones.find_children("*", "MeshInstance3D", true, false):
		var shape := node as MeshInstance3D
		if not (shape.name.ends_with("cloak") or shape.name.ends_with("staff")):
			_add_piece(tool, shape, bones, parts, turn)
	tool.index()
	body.free()
	return tool.commit()


func _add_piece(
	tool: SurfaceTool, shape: MeshInstance3D, bones: Skeleton3D, parts: Array, turn: Transform3D
) -> void:
	var skin := shape.skin
	var poses: Array[Transform3D] = []
	var is_wanted: Array[bool] = []
	for index in skin.get_bind_count():
		var bone := skin.get_bind_bone(index)
		if bone < 0:
			bone = bones.find_bone(skin.get_bind_name(index))
		poses.append(turn * bones.get_bone_global_pose(bone) * skin.get_bind_pose(index))
		var title := bones.get_bone_name(bone)
		is_wanted.append(parts.any(func(part: String) -> bool: return title.begins_with(part)))
	var data := shape.mesh.surface_get_arrays(0)
	var points := data[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := data[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var uvs := data[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var joints: Variant = data[Mesh.ARRAY_BONES]
	var weights := data[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array
	var per := weights.size() / points.size()
	var order := data[Mesh.ARRAY_INDEX] as PackedInt32Array
	for corner in range(0, order.size(), 3):
		if not range(3).all(
			func(k: int) -> bool:
				return _belongs(order[corner + k], per, joints, weights, is_wanted)
		):
			continue
		var places := PackedVector3Array()
		var ways := PackedVector3Array()
		for k in 3:
			var vertex := order[corner + k]
			var point := Vector3.ZERO
			var normal := Vector3.ZERO
			for j in per:
				var share := weights[vertex * per + j]
				if share > 0.0:
					var pose := poses[joints[vertex * per + j]]
					point += pose * points[vertex] * share
					normal += pose.basis * normals[vertex] * share
			places.append(point)
			ways.append(normal.normalized())
		if parts == FACE and Array(places).any(_is_shoulder):
			continue
		for k in 3:
			tool.set_uv(uvs[order[corner + k]])
			tool.set_normal(ways[k])
			tool.add_vertex(places[k])


## Where a neck widens into the shoulders. The robe has shoulders of its own, and these would stick
## out of it.
func _is_shoulder(point: Vector3) -> bool:
	return point.y < 0.045 and absf(point.x) > 0.055 and point.z < 0.045


func _belongs(
	vertex: int, per: int, joints: Variant, weights: PackedFloat32Array, is_wanted: Array[bool]
) -> bool:
	var share := 0.0
	for j in per:
		if is_wanted[joints[vertex * per + j]]:
			share += weights[vertex * per + j]
	return share > 0.5


# --- Cloth ---


## A robe that reaches the ground, a mantle over it, two sleeves and two hands.
func _body(title: String, right: Mesh, left: Mesh, right_at: Vector3, left_at: Vector3) -> void:
	_cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hands.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Height, half width, half depth, how far forward, depth of the folds.
	_lathe(
		[
			[0.0, 0.34, 0.28, 0.0, 0.13],
			[0.18, 0.31, 0.25, 0.0, 0.11],
			[0.55, 0.255, 0.205, 0.0, 0.08],
			[0.95, 0.205, 0.160, 0.0, 0.04],
			[1.22, 0.205, 0.145, 0.0, 0.02],
			[1.36, 0.200, 0.125, -0.01, 0.0],
			[1.44, 0.105, 0.095, -0.01, 0.0],
			[1.50, 0.066, 0.070, 0.0, 0.0],
		],
		9.0,
		0.0
	)
	_lathe(
		[
			[0.98, 0.315, 0.225, 0.0, 0.07],
			[1.14, 0.285, 0.200, 0.0, 0.05],
			[1.30, 0.245, 0.165, -0.01, 0.02],
			[1.41, 0.165, 0.120, -0.01, 0.01],
			[1.475, 0.082, 0.086, -0.005, 0.0],
		],
		7.0,
		2.0
	)
	for hand: Array in [[right, right_at, 1.0], [left, left_at, -1.0]]:
		var wrist := hand[1] as Vector3
		var side := hand[2] as float
		var shoulder := Vector3(0.20 * side, 1.33, 0.0)
		var elbow := shoulder.lerp(wrist, 0.5) + Vector3(0.10 * side, -0.16, -0.02)
		if absf(wrist.x) > 0.4:
			elbow = shoulder.lerp(wrist, 0.5) + Vector3(0.0, -0.05, 0.0)
		_sleeve([shoulder, elbow, wrist], [0.075, 0.066, 0.058])
		var way := (wrist - elbow).normalized()
		var place := Transform3D(Basis.looking_at(way, Vector3.UP, true), wrist - way * 0.02)
		if side < 0.0:
			place = place * Transform3D(Basis.FLIP_X, Vector3.ZERO)
		_put(_hands, hand[0] as Mesh, place, side < 0.0)
	_cloth.generate_normals()
	_cloth.index()
	_hands.index()
	var whole := _cloth.commit()
	_save(_hands.commit(whole), title)


func _lathe(rings: Array, folds: float, phase: float) -> void:
	for ring in rings.size() - 1:
		for side in SIDES:
			var corners: Array[Vector3] = []
			for corner: Array in [
				[ring, side], [ring + 1, side], [ring + 1, side + 1], [ring, side + 1]
			]:
				corners.append(_on_ring(rings[corner[0]], corner[1], folds, phase))
			_quad(corners, _depth_of(side, folds, phase), _depth_of(side + 1, folds, phase))


func _on_ring(ring: Array, side: int, folds: float, phase: float) -> Vector3:
	var angle := TAU * side / SIDES
	var fold := 1.0 + (ring[4] as float) * cos(angle * folds + phase + sin(angle * 2.0) * 1.3)
	return Vector3(sin(angle) * ring[1] * fold, ring[0], cos(angle) * ring[2] * fold + ring[3])


## Dark in the hollows of the folds.
func _depth_of(side: int, folds: float, phase: float) -> float:
	var angle := TAU * side / SIDES
	return 0.72 + 0.28 * cos(angle * folds + phase + sin(angle * 2.0) * 1.3)


func _quad(corners: Array[Vector3], first: float, second: float) -> void:
	var shades: Array[float] = [first, first, second, second]
	for index: int in [0, 1, 2, 0, 2, 3]:
		_cloth.set_color(Color(shades[index], 0.0, 0.0))
		_cloth.add_vertex(corners[index])


func _sleeve(line: Array[Vector3], widths: Array[float]) -> void:
	var rounds := 12
	for part in line.size() - 1:
		var way := (line[part + 1] - line[part]).normalized()
		var across := Basis.looking_at(way, Vector3.UP)
		for side in rounds:
			var corners: Array[Vector3] = []
			for corner: Array in [
				[part, side], [part + 1, side], [part + 1, side + 1], [part, side + 1]
			]:
				var angle: float = TAU * corner[1] / rounds
				var width: float = widths[corner[0]]
				corners.append(
					(
						line[corner[0]]
						+ across.x * cos(angle) * width
						+ across.y * sin(angle) * width * 1.25
					)
				)
			_quad(corners, 0.8, 0.95)


## Drawn over the hair, open before the face.
func _hood() -> void:
	_cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = [
		[1.40, 0.170, 0.135, -0.01],
		[1.50, 0.128, 0.128, -0.005],
		[1.60, 0.122, 0.142, 0.0],
		[1.70, 0.116, 0.144, 0.0],
		[1.77, 0.086, 0.112, -0.005],
		[1.80, 0.020, 0.030, -0.02],
	]
	var steps := 26
	var opening := deg_to_rad(52.0)
	for ring in rings.size() - 1:
		for step in steps:
			var corners: Array[Vector3] = []
			for corner: Array in [
				[ring, step], [ring + 1, step], [ring + 1, step + 1], [ring, step + 1]
			]:
				var angle := lerpf(opening, TAU - opening, float(corner[1]) / steps)
				var row: Array = rings[corner[0]]
				corners.append(Vector3(sin(angle) * row[1], row[0], cos(angle) * row[2] + row[3]))
			_quad(corners, 0.9, 0.9)
	_cloth.generate_normals()
	_cloth.index()
	_save(_cloth.commit(), "hood")


func _put(tool: SurfaceTool, piece: Mesh, place: Transform3D, is_flipped: bool) -> void:
	var data := piece.surface_get_arrays(0)
	var points := data[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var normals := data[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var uvs := data[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var order := data[Mesh.ARRAY_INDEX] as PackedInt32Array
	for corner in range(0, order.size(), 3):
		for k: int in [0, 2, 1] if is_flipped else [0, 1, 2]:
			var vertex := order[corner + k]
			tool.set_uv(uvs[vertex])
			tool.set_normal((place.basis * normals[vertex]).normalized())
			tool.add_vertex(place * points[vertex])


func _save(mesh: Mesh, title: String) -> void:
	for surface in mesh.get_surface_count():
		(mesh as ArrayMesh).surface_set_material(surface, null)
	print(title, " ", (mesh as ArrayMesh).surface_get_array_len(0), " ", mesh.get_aabb())
	ResourceSaver.save(mesh, OUT + title + ".res", ResourceSaver.FLAG_COMPRESS)
