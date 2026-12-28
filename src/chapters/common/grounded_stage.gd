class_name GroundedStage
extends Node3D
## Holds everything a chapter places on its [Region]. In here, y means height above the ground.
##
## The land can be baked anew without moving a single trigger, camera or creature: when the stage
## enters the tree it lifts its children onto whatever is there. Plain [Node3D] folders and an
## [AutoPath] are looked into, and the points of a [Path3D] are laid on the ground one by one.
## The region has to stand before the stage in the scene tree.


func _enter_tree() -> void:
	_lift_children(self)


func _lift_children(folder: Node) -> void:
	for child in folder.get_children():
		if child is Path3D:
			_lay_out(child as Path3D)
		elif _is_folder(child):
			_lift_children(child)
		elif child is Node3D:
			_lift(child as Node3D)


func _is_folder(node: Node) -> bool:
	return node is AutoPath or (node.get_class() == "Node3D" and node.get_script() == null)


func _lift(node: Node3D) -> void:
	var here := node.global_position
	node.global_position.y += _ground(here)


func _lay_out(path: Path3D) -> void:
	# The curve belongs to the scene file, and a retry must not lift it a second time.
	path.curve = path.curve.duplicate()
	for index in path.curve.point_count:
		var point := path.to_global(path.curve.get_point_position(index))
		point.y += _ground(point)
		path.curve.set_point_position(index, path.to_local(point))


func _ground(point: Vector3) -> float:
	var region := Region.at(get_tree(), point)
	return region.height_at(point) if region != null else 0.0
