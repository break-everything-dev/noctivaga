@tool
class_name OnGround
extends Node3D
## Whatever is placed in here stands on the ground.
##
## The children keep the x and z they were given; their height comes from the [Region] beneath
## them, so the land can be shaped again without touching the chapter. A child with the metadata
## [code]lift[/code] floats that many metres above the ground. Runs in the editor as well.

const LIFT := &"lift"


func _enter_tree() -> void:
	settle()


## Puts every child on the ground again.
func settle() -> void:
	for child in get_children():
		if child is Node3D:
			_drop(child as Node3D)


func _drop(what: Node3D) -> void:
	var place := global_transform * what.position
	var region := Region.at(get_tree(), place)
	if region == null:
		return
	var lift := what.get_meta(LIFT, 0.0) as float
	place.y = region.height_at(place) + lift
	what.position = global_transform.affine_inverse() * place
