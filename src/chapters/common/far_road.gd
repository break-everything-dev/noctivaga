class_name FarRoad
extends MeshInstance3D
## The Road Where the Silent Ones Walk, far out, as a pale line over the hills of the backdrop.
##
## Laid once at the start over whatever hills the region was baked with.

const _STEP := 14.0
const _HEIGHT := 400.0

## The way it takes, as points on the map in metres.
@export var points := PackedVector2Array(
	[
		Vector2(-300, -56),
		Vector2(-620, -40),
		Vector2(-1050, -330),
		Vector2(-1500, -420),
		Vector2(-1900, -900),
		Vector2(-2200, -1500),
		Vector2(-2050, -2300)
	]
)
@export var width := 15.0
## Metres off the ground: hills far away are too coarse to lie flat on.
@export var lift := 1.6


func _ready() -> void:
	var region := Region.at(get_tree(), global_position)
	var hills := region.get_node_or_null("Backdrop") as MeshInstance3D if region != null else null
	if hills != null:
		mesh = _lay(hills.mesh.generate_triangle_mesh())


func _lay(hills: TriangleMesh) -> ArrayMesh:
	var line := Curve2D.new()
	for index in points.size():
		var before := points[maxi(index - 1, 0)]
		var after := points[mini(index + 1, points.size() - 1)]
		var tangent := (after - before) * 0.17
		line.add_point(points[index], -tangent, tangent)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var length := line.get_baked_length()
	for step in int(length / _STEP):
		var here := line.sample_baked(step * _STEP)
		var ahead := line.sample_baked(step * _STEP + 1.0)
		var side := (ahead - here).orthogonal().normalized() * width * 0.5
		var top := maxf(_ground(hills, here - side), _ground(hills, here + side)) + lift
		for edge: Vector2 in [here - side, here + side]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(edge.x, top, edge.y))
	return tool.commit()


func _ground(hills: TriangleMesh, at: Vector2) -> float:
	var hit := hills.intersect_ray(Vector3(at.x, _HEIGHT, at.y), Vector3.DOWN)
	return (hit["position"] as Vector3).y if not hit.is_empty() else 0.0
