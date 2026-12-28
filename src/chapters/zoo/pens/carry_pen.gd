extends ZooPen
## She lies where she fell. He picks her up, and two hounds have heard it.

const _NAANI := "res://src/companion/naani.tscn"


func build() -> void:
	rocks(8, 30.0)
	var naani := put(_NAANI, Vector3(-1.5, 0, 22)) as Naani
	var pack := HoundPack.new()
	pack.size = 2
	pack.position = ground_at(Vector3(-10, 0, -24))
	add_child(pack)
	await get_tree().create_timer(0.8, false).timeout
	naani.collapse()
	await get_tree().create_timer(2.2, false).timeout
	player.carry(naani)
