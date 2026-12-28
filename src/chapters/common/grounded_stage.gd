class_name GroundedStage
extends Node3D
## Holds everything a chapter places on its [Region]. In here, y means height above the ground.
##
## The land can be baked anew without moving a single trigger, camera or creature: when the stage
## enters the tree it lifts its children onto whatever is there. Plain [Node3D] folders, an
## [Episode] and an [AutoPath] are looked into, and the points of a [Path3D] are laid on the
## ground one by one. The region has to stand before the stage in the scene tree.


func _enter_tree() -> void:
	# The children are not in the tree yet, so everything is reckoned from their own transforms.
	_lift_children(self, global_transform)


func _lift_children(folder: Node, at: Transform3D) -> void:
	for child in folder.get_children():
		if child is Path3D:
			_lay_out(child as Path3D, at)
		elif _is_folder(child):
			_lift_children(child, at * (child as Node3D).transform)
		elif child is Node3D:
			var node := child as Node3D
			node.position.y += _ground(at * node.position)


func _is_folder(node: Node) -> bool:
	var is_plain := node.get_class() == "Node3D" and node.get_script() == null
	return is_plain or node is Episode or node is AutoPath


func _lay_out(path: Path3D, at: Transform3D) -> void:
	# The curve belongs to the scene file, and a retry must not lift it a second time.
	path.curve = path.curve.duplicate()
	for index in path.curve.point_count:
		var point := path.curve.get_point_position(index)
		point.y += _ground(at * path.transform * point)
		path.curve.set_point_position(index, point)


func _ground(point: Vector3) -> float:
	var region := Region.at(get_tree(), point)
	return region.height_at(point) if region != null else 0.0
