class_name RoadStrip
extends MeshInstance3D
## A road laid over the ground of a region along a path, when the scene starts.
##
## UV runs across (0 to 1) and along (metres), so a material can carry kerbs, joints or a
## moving surface. [member speed] is for roads that move: metres per second towards the end.

@export var line: Path3D
@export var width := 9.0
@export var lift := 0.06
## Follow the ground across the road as well. Off: the road is level from kerb to kerb.
@export var drape := false
@export var speed := 0.0:
	set(value):
		speed = value
		if is_node_ready():
			_drive()

var _travelled := 0.0


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _lay()
	material_override = material_override.duplicate()
	_drive()


func _process(delta: float) -> void:
	if not is_zero_approx(speed):
		_travelled = fposmod(_travelled + speed * delta, 1000.0)
		_drive()


func _drive() -> void:
	(material_override as ShaderMaterial).set_shader_parameter(&"travelled", _travelled)


func _lay() -> ArrayMesh:
	var curve := line.curve
	var length := curve.get_baked_length()
	var region := Region.at(get_tree(), line.to_global(curve.sample_baked(length * 0.5)))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := maxi(int(length), 1)
	var across := 5
	for row in rows + 1:
		var along := length * row / rows
		var here := line.to_global(curve.sample_baked(along))
		var ahead := line.to_global(curve.sample_baked(minf(along + 1.0, length)))
		var behind := line.to_global(curve.sample_baked(maxf(along - 1.0, 0.0)))
		var side := (ahead - behind).slide(Vector3.UP).normalized().cross(Vector3.UP)
		var level := region.height_at(here) if region else here.y
		for column in across:
			var share := float(column) / (across - 1)
			var at := here + side * (share - 0.5) * width
			at.y = (region.height_at(at) if region and drape else level) + lift
			tool.set_uv(Vector2(share, along))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(to_local(at))
	for row in rows:
		for column in across - 1:
			var a := row * across + column
			for index: int in [a, a + across, a + 1, a + 1, a + across, a + across + 1]:
				tool.add_index(index)
	tool.generate_tangents()
	return tool.commit()
