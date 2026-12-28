class_name Vista
extends Node3D
## The Land below the Tower: sets everything placed in it down on the hills of its region.
##
## In here, y means metres above the hill. It is only there while the Glass is in use, because its
## sky and its faint light would otherwise shine into the Tower.

const _FROM := 900.0

@export var region: Region
@export var sky: NightSky
## Set down on the hills, each with whatever is beneath it.
@export var places: Array[Node3D] = []


func _ready() -> void:
	var hills := (region.get_node(^"Backdrop") as MeshInstance3D).mesh.generate_triangle_mesh()
	for place in places:
		place.position.y += _ground(hills, place.position)
	show_land(false)


func show_land(on: bool) -> void:
	visible = on
	process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED


## The air out there, for a camera that looks at it from indoors.
func air() -> Environment:
	return sky.environment()


func _ground(hills: TriangleMesh, at: Vector3) -> float:
	var hit := hills.intersect_ray(Vector3(at.x, _FROM, at.z), Vector3.DOWN)
	return (hit["position"] as Vector3).y if not hit.is_empty() else 0.0
