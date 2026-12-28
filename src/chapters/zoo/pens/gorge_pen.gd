extends ZooPen
## The Fountain in small: a light that leaps and dies, and Humpt Men who move only in between.

const _PERIOD := 13.0
const _LIT_SHARE := 0.5

var _light: OmniLight3D
var _source: LightSource3D
var _bands: Array[HumptBand] = []
var _time := 0.0


func build() -> void:
	rocks(20, 32.0)
	_light = lamp(Vector3(0, 16, -40), 90.0, Color(0.45, 0.6, 1.0)) as OmniLight3D
	_source = _light.get_child(0) as LightSource3D
	for x: float in [-8.0, 9.0]:
		var band := HumptBand.new()
		band.size = 2
		band.is_gated = true
		band.position = ground_at(Vector3(x, 0, -8))
		add_child(band)
		_bands.append(band)


func _process(delta: float) -> void:
	_time += delta
	var phase := fposmod(_time, _PERIOD) / _PERIOD
	var flame := smoothstep(0.0, 0.08, phase) * (1.0 - smoothstep(_LIT_SHARE, 0.62, phase))
	_light.light_energy = 14.0 * flame
	_source.strength = flame
	for band in _bands:
		band.light_gate = flame
