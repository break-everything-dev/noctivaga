class_name NavLayer
extends Node3D
## Holds the navigation tiles of one body size. Giants get a map of their own, because the
## tiles of both sizes overlap and Godot would try to stitch their edges together.

static var _giant_map := RID()

@export var giant := false


func _ready() -> void:
	if not giant:
		return
	for child in get_children():
		(child as NavigationRegion3D).set_navigation_map(giant_map())


## The map that giant-size agents must use:
## [code]agent.set_navigation_map(NavLayer.giant_map())[/code].
static func giant_map() -> RID:
	if not _giant_map.is_valid():
		_giant_map = NavigationServer3D.map_create()
		NavigationServer3D.map_set_cell_size(_giant_map, 0.25)
		NavigationServer3D.map_set_cell_height(_giant_map, 0.25)
		NavigationServer3D.map_set_edge_connection_margin(_giant_map, 1.0)
		NavigationServer3D.map_set_active(_giant_map, true)
	return _giant_map
