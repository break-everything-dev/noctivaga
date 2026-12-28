class_name ArmourGlow
extends RefCounted
## The light in the seams of the armour is his vigour: there is no bar on the screen.

const _FULL := 1.0
const _EMPTY := 0.06
## Below this the light beats like a tired heart.
const _FAILING := 0.35
const _BEATS_PER_SECOND := 1.3

var _materials: Array[BaseMaterial3D] = []
var _energies := PackedFloat32Array()
var _shown := 1.0
var _time := 0.0


## Finds everything on [param body] that glows. Each player gets materials of his own.
func setup(body: Node3D) -> void:
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		for surface in instance.mesh.get_surface_count():
			var material := instance.get_active_material(surface) as BaseMaterial3D
			if material == null or not material.emission_enabled:
				continue
			var own := material.duplicate() as BaseMaterial3D
			instance.set_surface_override_material(surface, own)
			_materials.append(own)
			_energies.append(own.emission_energy_multiplier)


func update(vigour: float, delta: float) -> void:
	_time += delta
	# It sinks slowly after a blow, so that the eye has time to catch it.
	_shown = move_toward(_shown, vigour, delta * 0.8)
	var level := lerpf(_EMPTY, _FULL, _shown)
	if _shown < _FAILING:
		var beat := maxf(sin(_time * TAU * _BEATS_PER_SECOND), 0.0)
		level *= lerpf(1.0, 0.35 + 1.1 * beat * beat, 1.0 - _shown / _FAILING)
	for index in _materials.size():
		_materials[index].emission_energy_multiplier = _energies[index] * level
