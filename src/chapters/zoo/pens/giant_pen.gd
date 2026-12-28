extends ZooPen
## A Giant and his two kilns, and cover to cross behind.

const _GIANT := "res://src/creatures/giant/giant.tscn"


func build() -> void:
	rocks(9, 26.0)
	rock(Vector3(-4, 0, 2), Vector3(5, 3.2, 1.6), 10.0)
	rock(Vector3(6, 0, -10), Vector3(5, 3.2, 1.6), -14.0)
	var giant := put(_GIANT, Vector3(-16, 0, -16)) as Giant
	for x: float in [-18.0, 18.0]:
		lamp(ground_at(Vector3(x, 0, -24)) + Vector3.UP * 1.5, 10.0, Color(1.0, 0.45, 0.2))
		var place := Marker3D.new()
		place.position = ground_at(Vector3(x, 0, -19))
		add_child(place)
		giant.work_places.append(place)
