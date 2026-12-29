class_name GlazedGround
extends Decal
## The rock round the Fountain, melted and set again as often as the flame has stood. Its edge is
## the edge of the heat, so that anybody can see where the flame burns before it does.
##
## The cracks light up with the flame and cool slowly after it, brightest on its side. The pictures
## are made by tools/world/build_glaze.py.

## Share of the way that the glow makes up in a second, while it heats and while it cools.
const _HEATS := 1.4
const _COOLS := 0.16
const _COLD := 0.5
const _HOT := 5.0

@export var rhythm: FountainRhythm

var _heat := 0.0


func _process(delta: float) -> void:
	var pace := _HEATS if rhythm.level > _heat else _COOLS
	_heat = lerpf(_heat, rhythm.level, 1.0 - exp(-pace * delta))
	emission_energy = lerpf(_COLD, _HOT, _heat)
