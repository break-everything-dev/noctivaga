class_name ShellShore
extends MultiMeshInstance3D
## The last shore of the sea that left: a white band of shells across the way, where the water stood
## for the longest time. There are thousands, so each is only a small fan of a few triangles.

const _RIBS := 7

## What they are made of.
@export var material: Material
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
	many.mesh = _shell()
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


## A scallop, hollow side down: a hinge, a scalloped edge, and a dome between them.
func _shell() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var hinge := Vector3(0.0, 0.04, 0.46)
	var top := Vector3(0.0, 0.27, 0.05)
	for rib in _RIBS:
		var one := _edge(rib)
		var two := _edge(rib + 1)
		for corner: Vector3 in [top, two, one]:
			tool.add_vertex(corner)
	for corner: Vector3 in [top, _edge(0), hinge, top, hinge, _edge(_RIBS)]:
		tool.add_vertex(corner)
	tool.generate_normals()
	tool.set_material(material)
	return tool.commit()


func _edge(rib: int) -> Vector3:
	var turn := lerpf(-2.2, 2.2, float(rib) / _RIBS)
	var out := 0.5 if rib % 2 == 0 else 0.43
	return Vector3(sin(turn) * out, 0.0, -cos(turn) * out + 0.05)
