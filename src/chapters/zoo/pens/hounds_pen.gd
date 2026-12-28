extends ZooPen
## Three Night-Hounds on patrol among rocks. Creep past them, or fight.


func build() -> void:
	rocks(14, 30.0)
	var pack := HoundPack.new()
	pack.position = ground_at(Vector3(0, 0, -14))
	pack.route = way(
		[Vector3(-16, 0, -10), Vector3(-6, 0, -22), Vector3(12, 0, -20), Vector3(16, 0, -4)]
	)
	add_child(pack)
