class_name EyesInTheDark
extends Node3D
## Pairs of small eyes along a wall. They look at the Wanderer, blink, and are gone as soon as any
## light touches them. Harmless; nobody has ever seen what they belong to.

const _GAP := 0.085
const _AFRAID_OF := 0.07
const _SPREAD := Vector3(2.4, 0.5, 2.4)

@export_range(1, 24) var pairs := 7
@export var seen_within := 26.0
@export var colour := Color(0.75, 0.9, 0.55)

var _mesh := SphereMesh.new()
var _homes: Array[Node3D] = []
var _open: Array[float] = []
var _until_change: Array[float] = []
var _material := StandardMaterial3D.new()
var _until_look := 0.0


func _ready() -> void:
	_mesh.radius = 0.017
	_mesh.height = 0.034
	_mesh.radial_segments = 8
	_mesh.rings = 4
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = colour
	_material.emission_enabled = true
	_material.emission = colour
	_material.emission_energy_multiplier = 1.6
	_mesh.material = _material
	for index in pairs:
		_add_pair()


func _process(delta: float) -> void:
	_until_look -= delta
	var player := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if player == null:
		return
	var is_looking := _until_look <= 0.0
	if is_looking:
		_until_look = 0.2
	for index in _homes.size():
		var home := _homes[index]
		_until_change[index] -= delta
		if is_looking:
			_consider(index, player)
		home.scale.y = move_toward(home.scale.y, maxf(_open[index], 0.01), delta * 9.0)
		home.visible = home.scale.y > 0.05


func _consider(index: int, player: Player) -> void:
	var home := _homes[index]
	var distance := home.global_position.distance_to(player.global_position)
	var is_lit := LightField.exposure_at(home.global_position) > _AFRAID_OF
	if is_lit or distance > seen_within or distance < 3.0:
		if is_lit and _open[index] > 0.0 and distance < seen_within:
			Audio.sfx(&"eyes_scatter", home.global_position)
		_open[index] = 0.0
		_until_change[index] = randf_range(1.5, 5.0)
	elif _until_change[index] <= 0.0:
		var is_blink := _open[index] > 0.0
		_open[index] = 0.0 if is_blink else 1.0
		_until_change[index] = randf_range(0.12, 0.3) if is_blink else randf_range(1.5, 6.0)
	if _open[index] > 0.0:
		home.look_at(player.global_position + Vector3.UP * 1.5)


func _add_pair() -> void:
	var home := Node3D.new()
	home.position = Vector3(
		randf_range(-_SPREAD.x, _SPREAD.x),
		randf_range(0.12, _SPREAD.y),
		randf_range(-_SPREAD.z, _SPREAD.z)
	)
	home.scale.y = 0.01
	for side: float in [-0.5, 0.5]:
		var eye := MeshInstance3D.new()
		eye.mesh = _mesh
		eye.position.x = side * _GAP
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		home.add_child(eye)
	add_child(home)
	var region := Region.at(get_tree(), home.global_position)
	if region != null:
		home.global_position.y = region.height_at(home.global_position) + home.position.y
	_homes.append(home)
	_open.append(0.0)
	_until_change.append(randf_range(0.2, 3.0))
