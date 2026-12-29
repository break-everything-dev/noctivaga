class_name FootTrail
extends MultiMeshInstance3D
## The footprints of many people going the same way, along a path of the region. They thin out
## towards the end, as people spread and wind comes in.

const _PRINT := Vector2(0.15, 0.36)
const _LIFT := 0.02

@export var path_id: StringName = &"way"
## Which part of the path, in metres north to south: from the larger z to the smaller.
@export var from_z := 500.0
@export var to_z := 360.0
@export var prints := 1500
@export var spread := 1.5
@export var seed_number := 250


func _ready() -> void:
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var region := Region.at(get_tree(), global_position)
	var line: Array[Vector3] = []
	for point in region.path_points(path_id):
		if point.z <= from_z and point.z >= to_z:
			line.append(point)
	multimesh = _lay(region, line)


func _lay(region: Region, line: Array[Vector3]) -> MultiMesh:
	var chance := RandomNumberGenerator.new()
	chance.seed = seed_number
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _print_mesh()
	many.instance_count = prints
	for index in prints:
		# More of them near the beginning.
		var place := pow(chance.randf(), 1.35) * (line.size() - 2)
		var step := int(place)
		var way := (line[step + 1] - line[step]).normalized()
		var at := line[step].lerp(line[step + 1], place - step)
		at += way.cross(Vector3.UP) * chance.randfn(0.0, spread)
		at.y = region.height_at(at) + _LIFT
		var turn := Basis(Vector3.UP, atan2(-way.x, -way.z) + chance.randfn(0.0, 0.22))
		var lean := Basis(Quaternion(Vector3.UP, region.normal_at(at)))
		many.set_instance_transform(index, Transform3D(lean * turn, at - global_position))
	return many


func _print_mesh() -> PlaneMesh:
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(0.5, 0.0)
	fade.width = 32
	fade.height = 32
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.45, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.0)])
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.045, 0.05, 0.062)
	material.albedo_texture = fade
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	var mesh := PlaneMesh.new()
	mesh.size = _PRINT
	mesh.material = material
	return mesh
