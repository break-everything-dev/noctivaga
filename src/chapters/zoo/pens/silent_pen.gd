extends ZooPen
## Two Silent Ones on their road. Cross it dark and slow.

const _SILENT := "res://src/creatures/silent_one/silent_one.tscn"


func build() -> void:
	rocks(6, 30.0)
	var road := way([Vector3(-40, 0, -8), Vector3(0, 0, -11), Vector3(40, 0, -8)])
	for x: float in [-20.0, 14.0]:
		var silent := put(_SILENT, Vector3(x, 0, -10), -90.0) as SilentOne
		silent.route = road
