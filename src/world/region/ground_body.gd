class_name GroundBody
extends StaticBody3D
## The collision of a region. Answers [code]Surface[/code]'s question: what is under this foot?

## Terrain layers, in the shader's order, as the names that footsteps and dust know.
const NAMES: Array[StringName] = [&"ash", &"ash", &"rock", &"gravel", &"moss", &"rock"]

@export var data: RegionData
## If set, the ground is this everywhere, whatever the region says: grass that has not died yet.
var covered_with := &""


func surface_at(point: Vector3) -> StringName:
	if covered_with != &"":
		return covered_with
	var local := to_local(point)
	return NAMES[data.surface(local.x, local.z)]
