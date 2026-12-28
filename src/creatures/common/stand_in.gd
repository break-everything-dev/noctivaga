class_name StandIn
extends RefCounted
## A plain body of the right size with a clear front, for creatures whose model is not made yet.
## It faces +Z like a model would.

const _NOSE_COLOUR := Color(0.85, 0.8, 0.6)


static func build(size: Vector3, colour: Color) -> Node3D:
	var body := Node3D.new()
	var is_long := size.z > size.y
	var trunk := CapsuleMesh.new()
	trunk.radius = minf(size.x, size.y) * 0.5
	trunk.height = maxf(size.y, size.z)
	if is_long:
		trunk.radius *= 0.8
	var place := Vector3(0.0, size.y * (0.62 if is_long else 0.5), 0.0)
	var turn := Basis(Vector3.RIGHT, PI * 0.5) if is_long else Basis.IDENTITY
	_add(body, trunk, colour, Transform3D(turn, place))
	var nose := PrismMesh.new()
	nose.size = Vector3(size.x * 0.4, size.x * 0.6, size.x * 0.25)
	var tip := Vector3(0.0, size.y * 0.85, (size.z if is_long else size.x) * 0.5)
	_add(body, nose, _NOSE_COLOUR, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), tip))
	return body


static func _add(body: Node3D, mesh: PrimitiveMesh, colour: Color, place: Transform3D) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = place
	body.add_child(part)
