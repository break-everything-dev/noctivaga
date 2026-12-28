extends ZooPen
## A lit door that draws. Look away, spin the Diskos, or send the Word.


func build() -> void:
	rocks(5, 30.0)
	rock(Vector3(-4, 0, -36), Vector3(5, 6, 5))
	rock(Vector3(4, 0, -36), Vector3(5, 6, 5))
	lamp(ground_at(Vector3(0, 0, -35)) + Vector3.UP * 2.0, 14.0, Color(1.0, 0.9, 0.7))
	var house := HousePull.new()
	house.position = ground_at(Vector3(0, 0, -34)) + Vector3.UP
	add_child(house)
