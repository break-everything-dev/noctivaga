extends ZooPen
## Naani, a fire to rest at, and hounds far off for her to hear.

const _NAANI := "res://src/companion/naani.tscn"


func build() -> void:
	rocks(16, 34.0)
	put(_NAANI, Vector3(-1.5, 0, 25))
	lamp(ground_at(Vector3(4, 0, 17)) + Vector3.UP * 0.9, 9.0, Color(1.0, 0.42, 0.18), true)
	var pack := HoundPack.new()
	pack.size = 2
	pack.position = ground_at(Vector3(12, 0, -32))
	add_child(pack)
