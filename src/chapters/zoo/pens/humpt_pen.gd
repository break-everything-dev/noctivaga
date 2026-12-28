extends ZooPen
## Three Humpt Men in the dark between two lights, with rocks to peep from.


func build() -> void:
	rocks(18, 26.0)
	lamp(ground_at(Vector3(0, 0, 22)) + Vector3.UP * 1.4, 9.0, Color(0.7, 0.85, 1.0))
	lamp(ground_at(Vector3(0, 0, -34)) + Vector3.UP * 1.4, 9.0, Color(0.7, 0.85, 1.0))
	var band := HumptBand.new()
	band.position = ground_at(Vector3(0, 0, -6))
	add_child(band)
