class_name FrontRow
extends Node3D
## Those who stand nearest to the Road: real faces, robes that reach the ground, no two of one
## height. Their heads follow her as she goes by. When they are allowed to shout, they lean out and
## point down the Road.
##
## Behind them stands the [Multitude], who are many and need no faces.

const _FOLDER := "res://assets/models/last_road/mourners/"
const _SHADER := preload("res://src/chapters/last_road/mourner.gdshader")
const _FACES: Array[StringName] = [&"youth", &"monstruwacan", &"naani"]
const _NECK := Vector3(0.0, 1.455, -0.005)
const _DYES: Array[Color] = [
	Color(0.23, 0.25, 0.31),
	Color(0.30, 0.29, 0.28),
	Color(0.17, 0.19, 0.27),
	Color(0.36, 0.34, 0.30),
	Color(0.27, 0.12, 0.10),
	Color(0.21, 0.24, 0.23),
	Color(0.62, 0.59, 0.52),
]
const _SEEN_FROM := 46.0
## Heads farther away than this keep still.
const _NOTICED_FROM := 24.0
## Nobody is drawn this close to the eye: he would be a wall of cloth.
const _TOO_CLOSE := 1.3
const _TURNS := 1.15
const _LEANS := 0.21

@export var line: Path3D
## Metres between two of them, and from the middle of the Road.
@export var spacing := 1.9
@export var beside := 3.05
@export var seed_number := 3

## Whom they look at.
var watched: Node3D
## 0 they stand and grieve, 1 they shout and point.
var urge := 0.0

var _people: Array[Node3D] = []
var _bodies: Array[MeshInstance3D] = []
var _pointing: Array[MeshInstance3D] = []
var _heads: Array[Node3D] = []
var _homes: Array[Transform3D] = []
var _chances := PackedFloat32Array()
var _sides := PackedFloat32Array()
## How far behind the others each stands before he presses forward.
var _back := PackedFloat32Array()
var _cloth := ShaderMaterial.new()
var _skins: Dictionary[StringName, ShaderMaterial] = {}
var _time := 0.0


func _ready() -> void:
	_cloth.shader = _SHADER
	for face in _FACES:
		var skin := ShaderMaterial.new()
		skin.shader = _SHADER
		skin.set_shader_parameter(&"is_cloth", false)
		skin.set_shader_parameter(
			&"skin", load("res://assets/models/%s/%s_albedo.webp" % [face, face])
		)
		_skins[face] = skin


## Stands them on both sides between two points of the Road, in metres along it, leaving
## [param gaps] free for somebody who has a place of his own. [param held_back] metres is how far
## from it they wait until they are urged.
func stand(from: float, to: float, gaps: Array[float] = [], held_back: float = 0.0) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_number + _people.size()
	var region := Region.at(get_tree(), line.to_global(line.curve.sample_baked(from)))
	for side: float in [-1.0, 1.0]:
		var along := from + random.randf() * spacing
		while along < to:
			var is_free := gaps.any(
				func(gap: float) -> bool:
					return signf(gap) == side and absf(absf(gap) - along) < 1.1
			)
			if not is_free:
				_add_somebody(random, region, along, side, held_back)
			along += spacing * random.randf_range(0.72, 1.35)


func _add_somebody(
	random: RandomNumberGenerator, region: Region, along: float, side: float, held_back: float
) -> void:
	var frame := line.global_transform * line.curve.sample_baked_with_rotation(along)
	var right := frame.basis.x.slide(Vector3.UP).normalized()
	var at := frame.origin + right * side * (beside + random.randf_range(-0.12, 0.45))
	at.y = maxf(region.height_at(at), frame.origin.y - 0.4) if region != null else at.y
	var inward := -right * side
	var turn := Basis(Vector3.UP, atan2(inward.x, inward.z) + random.randfn(0.0, 0.22))
	var who := Node3D.new()
	who.top_level = true
	add_child(who)
	var tall := random.randf_range(0.86, 1.07)
	var build := Vector3(tall * random.randf_range(0.93, 1.12), tall, tall)
	_people.append(who)
	_homes.append(Transform3D(turn.scaled_local(build), at))
	_chances.append(random.randf())
	_sides.append(side)
	_back.append(held_back)
	var dye := _DYES[random.randi() % _DYES.size()]
	var face := _FACES[random.randi() % _FACES.size()]
	_bodies.append(_piece(who, "hold", face, dye))
	# He stands on the left of the Road and points along it with the arm that is on that side.
	_pointing.append(_piece(who, "point_l" if side > 0.0 else "point_r", face, dye))
	_pointing[-1].visible = false
	_heads.append(_head(who, face, dye, random))
	who.global_transform = _homes[-1]


## One of them by himself, for a place of his own. Large heads make small people.
func somebody(title: String, face: StringName, dye: Color, head_size: float = 1.24) -> Node3D:
	var who := Node3D.new()
	_piece(who, title, face, dye)
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var head := _head(who, face, dye, random)
	head.scale = Vector3.ONE * head_size
	for hood in head.get_children():
		hood.queue_free()
	return who


func _piece(who: Node3D, title: String, face: StringName, dye: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = load("%s%s.res" % [_FOLDER, title]) as Mesh
	piece.set_surface_override_material(0, _cloth)
	if piece.mesh.get_surface_count() > 1:
		piece.set_surface_override_material(1, _skins[&"naani"])
	_dress(piece, dye, _complexion(face))
	who.add_child(piece)
	return piece


func _head(
	who: Node3D, face: StringName, dye: Color, random: RandomNumberGenerator
) -> MeshInstance3D:
	var head := MeshInstance3D.new()
	head.mesh = load("%shead_%s.res" % [_FOLDER, face]) as Mesh
	head.material_override = _skins[face]
	head.position = _NECK
	head.scale = Vector3(random.randf_range(0.93, 1.07), random.randf_range(0.95, 1.05), 1.0)
	_dress(head, dye, _complexion(face) * random.randf_range(0.55, 1.08))
	head.set_instance_shader_parameter(&"stands_at", _NECK.y)
	who.add_child(head)
	if random.randf() < 0.55:
		var hood := MeshInstance3D.new()
		hood.mesh = load(_FOLDER + "hood.res") as Mesh
		hood.material_override = _cloth
		hood.position = -_NECK
		_dress(hood, dye, 1.0)
		head.add_child(hood)
	return head


func _dress(piece: MeshInstance3D, dye: Color, complexion: float) -> void:
	piece.set_instance_shader_parameter(&"dye", dye)
	piece.set_instance_shader_parameter(&"complexion", complexion)
	piece.set_instance_shader_parameter(&"phase", randf())
	piece.visibility_range_end = _SEEN_FROM
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func _complexion(_face: StringName) -> float:
	return 1.0


func _process(delta: float) -> void:
	_time += delta
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	for index in _people.size():
		var home := _homes[index]
		var away := home.origin - eye.global_position
		_people[index].visible = Vector2(away.x, away.z).length() > _TOO_CLOSE
		if away.length() < _SEEN_FROM:
			_live(index, home, delta)


func _live(index: int, home: Transform3D, delta: float) -> void:
	var chance := _chances[index]
	# Not all at once: a shout runs through people.
	var moved := smoothstep(chance * 0.5, chance * 0.5 + 0.5, urge)
	var who := _people[index]
	var inward := home.basis.z.normalized()
	var down_the_road := -line.global_basis.z.normalized()
	var place := home
	place.origin -= inward * _back[index] * (1.0 - moved)
	place.origin.y += absf(sin(_time * 8.0 + chance * 20.0)) * 0.05 * moved * (1.0 - moved) * 4.0
	var sway := sin(_time * (0.5 + chance * 0.4) + chance * 30.0) * 0.014
	var over := (inward + down_the_road * 0.8).normalized()
	var lean := Basis(Vector3.UP.cross(over).normalized(), _LEANS * moved + sway)
	place.basis = lean * place.basis
	who.global_transform = place
	var points := moved > 0.45 and chance > 0.28
	_pointing[index].visible = points
	_bodies[index].visible = not points
	if watched != null and watched.global_position.distance_to(place.origin) < _NOTICED_FROM:
		_look(index, place, delta)


func _look(index: int, place: Transform3D, delta: float) -> void:
	var to := place.affine_inverse() * watched.global_position
	var yaw := clampf(atan2(to.x, to.z), -_TURNS, _TURNS)
	var pitch := clampf(-atan2(to.y - 1.55, Vector2(to.x, to.z).length()), -0.3, 0.45)
	var head := _heads[index]
	var weight := 1.0 - exp(-delta * (1.6 + _chances[index] * 2.0))
	head.rotation.y = lerp_angle(head.rotation.y, yaw * 0.85, weight)
	head.rotation.x = lerp_angle(head.rotation.x, pitch * 0.8, weight)
