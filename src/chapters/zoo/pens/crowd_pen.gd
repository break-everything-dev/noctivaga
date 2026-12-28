extends ZooPen
## Twelve creatures at once: the budget (docs/ARCHITECTURE.md, section 9) is measured here.


func build() -> void:
	rocks(20, 40.0)
	for x: float in [-16.0, 16.0]:
		var pack := HoundPack.new()
		pack.size = 4
		pack.is_relentless = true
		pack.position = ground_at(Vector3(x, 0, -6))
		add_child(pack)
	var band := HumptBand.new()
	band.size = 4
	band.is_relentless = true
	band.position = ground_at(Vector3(0, 0, -16))
	add_child(band)
