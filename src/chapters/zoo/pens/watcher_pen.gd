extends ZooPen
## Below the ear. The ball grows and reddens as it stirs; every noise counts.

var _ear := WatcherEar.new()
var _sign := MeshInstance3D.new()


func build() -> void:
	rocks(8, 30.0)
	_ear.position = Vector3(0, 40, -50)
	add_child(_ear)
	_sign.mesh = SphereMesh.new()
	var material := StandardMaterial3D.new()
	material.emission_enabled = true
	_sign.material_override = material
	_sign.position = Vector3(0, 14, -46)
	add_child(_sign)


func _process(_delta: float) -> void:
	_sign.scale = Vector3.ONE * (1.0 + _ear.quiver * 6.0)
	var colour := Color(0.3, 0.5, 1.0).lerp(Color(1.0, 0.2, 0.1), _ear.quiver)
	(_sign.material_override as StandardMaterial3D).emission = colour
