extends ZooPen
## A fire, and four Night-Hounds that already know. They circle the light and grow bolder.


func build() -> void:
	rocks(8, 34.0)
	lamp(ground_at(Vector3(0, 0, 16)) + Vector3.UP * 0.9, 11.0, Color(1.0, 0.42, 0.18), true)
	var pack := HoundPack.new()
	pack.size = 4
	pack.position = ground_at(Vector3(0, 0, -6))
	add_child(pack)
	await get_tree().create_timer(1.0, false).timeout
	for hound in pack.hounds:
		hound.senses.alert(player.global_position, 1.0)
