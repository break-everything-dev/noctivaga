class_name Roadside
extends Node3D
## What he passes while he walks beside her. Everybody whom the journey has known stands somewhere
## in the first row; the lights are lifted, hill after hill; and then nobody stands there any more.

## Metres along the Road from where she lies, negative on the left, where he walks.
const _CORIN := -15.0
const _WARDEN := 29.0
const _CHILD := -42.0
const _ROW_BEGINS := -9.0
## The last of them stand this far before the place where the living have to stop.
const _ROW_ENDS := 24.0
const _SALUTES_AT := 10.0
const _LAST_HILL := 520.0
const _HELMET := "res://assets/models/last_road/mourners/helmet.res"
const _WATCHMAN := "res://assets/models/watchman/watchman_%s.webp"
const _DRAWING := preload("res://assets/models/props/sun_drawing.glb")
const _SMALL := 0.66

@export var bier: Bier
@export var millions: Multitude
@export var row: FrontRow
## Those along the part of the Road where nobody has been allowed to stand.
@export var runners: FrontRow
@export var corin: Extra
@export var warden: Extra

var _starts := 0.0
var _edge := 0.0
var _has_saluted := false


## Everybody takes his place. The place of somebody who was lost is kept free.
func gather(to_the_edge: float, corin_lives: bool, far: float) -> void:
	var line := bier.line
	_starts = line.curve.get_closest_offset(line.to_local(bier.global_position))
	_edge = _starts + to_the_edge
	row.watched = bier.naani
	runners.visible = false
	var kept: Array[float] = []
	for place: float in [_CORIN, _WARDEN, _CHILD]:
		kept.append(signf(place) * (_starts + absf(place)))
	row.stand(_starts + _ROW_BEGINS, _edge - _ROW_ENDS, kept)
	runners.stand(_edge + 3.0, _edge + far, [], 2.4)
	corin.global_transform = _place(_CORIN)
	warden.global_transform = _place(_WARDEN)
	corin.visible = corin_lives
	if corin_lives:
		corin.play_part(&"wake", 2.8, 2.98, 0.05)
		_give_helmet.call_deferred(corin)
	else:
		_leave_helmet(_place(_CORIN))
	_show_the_sun(_place(_CHILD))
	millions.nobody_beyond = _z_at(_edge - _ROW_ENDS + 4.0)


## The calling has long gone by, for somebody who begins at the edge.
func be_quiet() -> void:
	millions.crest = _z_at(_edge) - _LAST_HILL


## The calling goes over them like wind over grass, away from the city and towards the light. Hill
## after hill lifts its lights; and beyond the last of the first row it leaves nobody behind it.
func lift_the_lights(seconds: float) -> void:
	var from := bier.global_position.z + 90.0
	var wave := create_tween()
	wave.tween_method(
		func(at: float) -> void: millions.crest = at, from, _z_at(_edge) - _LAST_HILL, seconds
	)
	var together := create_tween().set_trans(Tween.TRANS_SINE)
	together.tween_property(row, "urge", 0.24, seconds * 0.3)
	together.tween_property(row, "urge", 0.0, seconds * 0.7)


## The whole valley. Where nobody was allowed to stand they all come forward, as if they had been
## there in the dark the whole time; and they had.
func shout(seconds: float) -> void:
	runners.visible = true
	create_tween().tween_property(row, "urge", 1.0, seconds * 0.6)
	create_tween().tween_property(runners, "urge", 1.0, seconds)
	var lights := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	lights.tween_property(millions, "nobody_beyond", _z_at(_edge) - 420.0, seconds * 1.4)
	lights.tween_property(millions, "nobody_beyond", -100000.0, 0.01)


## They fall silent and step back, to leave two people alone among ten million.
func draw_back(seconds: float) -> void:
	for people: FrontRow in [row, runners]:
		create_tween().tween_property(people, "urge", 0.0, seconds)


func watch(whom: Node3D) -> void:
	row.watched = whom
	runners.watched = whom


func _physics_process(_delta: float) -> void:
	var away := bier.global_position.distance_to(warden.global_position)
	if not _has_saluted and away < _SALUTES_AT:
		_has_saluted = true
		warden.play_animation(&"salute_reversed")


func _z_at(along: float) -> float:
	return bier.line.to_global(bier.line.curve.sample_baked(along, true)).z


func _place(metres: float) -> Transform3D:
	var line := bier.line
	var frame := (
		line.global_transform * line.curve.sample_baked_with_rotation(_starts + absf(metres))
	)
	var right := frame.basis.x.slide(Vector3.UP).normalized()
	var at := frame.origin + right * signf(metres) * row.beside
	var region := Region.at(get_tree(), at)
	at.y = maxf(region.height_at(at), frame.origin.y - 0.4) if region != null else at.y
	return Transform3D(Basis.looking_at(-right * signf(metres), Vector3.UP), at)


## He has taken it off, and holds it by the rim.
func _give_helmet(who: Extra) -> void:
	var bones := who.skeleton()
	if bones == null:
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand_l"
	bones.add_child(hand)
	var helmet := _helmet()
	helmet.transform = Transform3D(
		Basis.from_euler(Vector3(2.6, 0.0, 0.4)), Vector3(0.0, 0.10, 0.06)
	)
	hand.add_child(helmet)


## Nobody has taken his place. Somebody has put down what was found of him.
func _leave_helmet(where: Transform3D) -> void:
	var helmet := _helmet()
	add_child(helmet)
	helmet.global_transform = where.translated_local(Vector3(0.0, 0.04, -0.2))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.74, 0.44)
	light.light_energy = 0.7
	light.omni_range = 2.6
	helmet.add_child(light)
	light.position = Vector3(0.18, 0.32, 0.22)


func _helmet() -> MeshInstance3D:
	var helmet := MeshInstance3D.new()
	helmet.mesh = load(_HELMET) as Mesh
	var metal := StandardMaterial3D.new()
	metal.albedo_texture = load(_WATCHMAN % "albedo") as Texture2D
	metal.normal_enabled = true
	metal.normal_texture = load(_WATCHMAN % "normal") as Texture2D
	metal.metallic = 0.7
	metal.roughness = 0.42
	helmet.material_override = metal
	return helmet


## A child, who has been told about it, and has drawn it, with a face.
func _show_the_sun(where: Transform3D) -> void:
	var child := row.somebody("lift", &"naani", Color(0.40, 0.37, 0.31))
	add_child(child)
	child.global_transform = Transform3D(
		where.basis.rotated(Vector3.UP, PI).scaled(Vector3.ONE * _SMALL), where.origin
	)
	var paper := _DRAWING.instantiate() as Node3D
	child.add_child(paper)
	paper.transform = Transform3D(
		Basis.from_euler(Vector3(-0.12, 0.0, 0.05)).scaled(Vector3.ONE * 1.7),
		Vector3(0.0, 1.66, 0.2)
	)
