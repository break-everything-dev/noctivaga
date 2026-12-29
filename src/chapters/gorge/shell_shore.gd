class_name ShellShore
extends MultiMeshInstance3D
## The last shore of the sea that left: a white band of shells across the way, where the water stood
## for the longest time.

@export var shells := 5200
## Half its length across the way, and half its width along it.
@export var half := Vector2(52.0, 3.4)
@export var bends := 5.0
@export var sizes := Vector2(0.10, 0.27)
@export var seed_number := 302


func _ready() -> void:
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var region := Region.at(get_tree(), global_position)
	var chance := RandomNumberGenerator.new()
	chance.seed = seed_number
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = multimesh.mesh
	many.instance_count = shells
	for index in shells:
		var x := chance.randf_range(-half.x, half.x)
		var wave := bends * sin(x * 0.06) + 1.2 * sin(x * 0.31)
		var at := global_position + Vector3(x, 0.0, wave + chance.randfn(0.0, half.y * 0.45))
		at.y = region.height_at(at)
		var lean := Basis(Quaternion(Vector3.UP, region.normal_at(at)))
		var turn := Basis.from_euler(
			Vector3(chance.randfn(0.0, 0.5), chance.randf() * TAU, chance.randfn(0.0, 0.5))
		)
		var size := lerpf(sizes.x, sizes.y, pow(chance.randf(), 2.0))
		var basis_now := (lean * turn).scaled(Vector3.ONE * size)
		many.set_instance_transform(index, Transform3D(basis_now, at - global_position))
	multimesh = many
