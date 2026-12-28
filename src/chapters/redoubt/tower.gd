class_name Tower
extends Node3D
## The Tower of Observation: its lamps, its whispering instruments, and the old man among them.

## Multiplies every lamp. 1 is the watch as usual.
@export_range(0.0, 1.5) var lamps := 1.0:
	set(value):
		lamps = value
		if is_node_ready():
			_show_lamps()
@export var lights: Array[Light3D] = []
@export var instruments: Array[Node3D] = []
@export var master: Extra
## Where the instruments whisper from.
@export var whisper: Node3D

var is_whispering := false

var _energies: Array[float] = []
var _needles: Array[Node3D] = []
var _drums: Array[Node3D] = []
var _rings: Array[Node3D] = []
var _voice: AudioStreamPlayer3D
var _dimming: Tween
var _time := 0.0


func _ready() -> void:
	for light in lights:
		_energies.append(light.light_energy)
	for instrument in instruments:
		for part in instrument.find_children("*", "Node3D", true, false):
			var title := String(part.name)
			if title.begins_with("needle") or title == "tongue":
				_needles.append(part)
			elif title == "drum":
				_drums.append(part)
			elif title == "ring":
				_rings.append(part)
	_show_lamps()


func _process(delta: float) -> void:
	if not is_whispering:
		return
	_time += delta
	for index in _needles.size():
		var unrest := sin(_time * (1.3 + index * 0.37)) * sin(_time * (0.41 + index * 0.13))
		_needles[index].rotation.z = unrest * 0.5
	for drum in _drums:
		drum.rotate_object_local(Vector3.RIGHT, delta * 0.3)
	for ring in _rings:
		ring.rotate_object_local(Vector3.UP, delta * 0.08)


## A hundred instruments, all night long.
func wake_instruments() -> void:
	if is_whispering:
		return
	is_whispering = true
	_voice = Audio.loop(&"instruments", whisper)


## In forty years they have never all stopped.
func stop_instruments() -> void:
	if not is_whispering:
		return
	is_whispering = false
	Audio.sfx(&"instruments_stop", whisper)
	if _voice != null:
		_voice.queue_free()


func dim(to: float, seconds: float) -> void:
	if _dimming != null:
		_dimming.kill()
	_dimming = create_tween()
	_dimming.tween_property(self, "lamps", to, seconds).set_trans(Tween.TRANS_SINE)


func _show_lamps() -> void:
	for index in lights.size():
		lights[index].light_energy = _energies[index] * lamps
