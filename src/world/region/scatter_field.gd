class_name ScatterField
extends Node3D
## The MultiMeshes of a region. Thins them out and draws them in to suit the quality preset.

var _reach: Dictionary[NodePath, Vector2] = {}


func _ready() -> void:
	for child in get_children():
		var tile := child as MultiMeshInstance3D
		if tile:
			_reach[get_path_to(tile)] = Vector2(
				tile.visibility_range_begin, tile.visibility_range_end
			)
	WorldQuality.register(self)


func apply_quality(preset: QualityPreset) -> void:
	for path in _reach:
		var tile := get_node(path) as MultiMeshInstance3D
		tile.visibility_range_begin = _reach[path].x * preset.scatter_reach
		tile.visibility_range_end = _reach[path].y * preset.scatter_reach
		if tile.is_in_group(&"thinnable"):
			var count := tile.multimesh.instance_count
			tile.multimesh.visible_instance_count = roundi(count * preset.scatter_density)
