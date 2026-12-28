class_name Region
extends Node3D
## A baked piece of the Night Land. Made by tools/world/build_region.sh, see docs/WORLD.md.
##
## Answers questions about the ground (height, normal, what a foot lands on, how well the
## bushes hide a man) without touching physics, so anything may ask every frame.

const SURFACES: Array[StringName] = [&"ash", &"sand", &"rock", &"scree", &"moss", &"cracked"]
const GROUP := &"region"

@export var region_id: StringName
@export var data: RegionData


func _enter_tree() -> void:
	add_to_group(GROUP)


## The region that holds [param point], or null. Convenient for things that are not its children.
static func at(tree: SceneTree, point: Vector3) -> Region:
	for node in tree.get_nodes_in_group(GROUP):
		var region := node as Region
		if region.contains(point):
			return region
	return null


func contains(point: Vector3) -> bool:
	var local := to_local(point)
	return data.bounds().has_point(Vector2(local.x, local.z))


## Height of the bare ground under [param point] in world space.
func height_at(point: Vector3) -> float:
	var local := to_local(point)
	return to_global(Vector3(0.0, data.height(local.x, local.z), 0.0)).y


func normal_at(point: Vector3) -> Vector3:
	var local := to_local(point)
	return global_basis * data.normal(local.x, local.z)


## One of [constant SURFACES]: picks the footstep sound and the dust.
func surface_at(point: Vector3) -> StringName:
	var local := to_local(point)
	return SURFACES[data.surface(local.x, local.z)]


## 0 in the open, 1 deep in a moss-bush. For stealth: only counts when crouching.
func cover_at(point: Vector3) -> float:
	var local := to_local(point)
	return data.cover(local.x, local.z)


## A marker from the layout file, by id. Null if there is none.
func marker(id: StringName) -> Marker3D:
	return get_node_or_null("Markers/%s" % id) as Marker3D


## The points of a path from the layout, on the ground, in world space.
func path_points(id: StringName) -> PackedVector3Array:
	var out := PackedVector3Array()
	for point: Vector3 in data.paths.get(id, PackedVector3Array()):
		out.append(to_global(point))
	return out
