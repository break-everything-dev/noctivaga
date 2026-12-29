class_name Sleeper
extends Node3D
## Something vast, asleep in the great hall. It cannot be fought and it is not explained.
##
## Its breath is the clock of the room. While it draws or lets go of the air, a walking man cannot
## be heard; in the silence between two breaths a dropped pin can. Every sound that is louder than
## the breath stirs it a little. A stone thrown far off stirs it too, but then it listens over
## there for a while.

## It has been disturbed: 1 is the first warning, 2 the last.
signal stirred(warning: int)
signal woke

enum Phase { IN, FULL, OUT, EMPTY }

const _CAPTION_EVERY := 5

@export var skin: MeshInstance3D
@export var dust: GPUParticles3D
## Something glows beneath it, and is covered and uncovered by its breath.
@export var underlight: Light3D
@export var underlight_energy := Vector2(1.2, 4.6)
@export var is_listening := true
## One bar in and one bar out, like the sound [code]sleeper_breath[/code].
@export_group("Breath, in seconds")
@export var draws := 2.8
@export var holds := 0.8
@export var lets_go := 2.4
@export var rests := 1.2
@export_group("Hearing")
## Metres of noise (as heard at its side) that pass unnoticed between two breaths and in the
## middle of one.
@export var hears_in_silence := 4.4
@export var hears_in_breath := 13.5
@export var reach := 44.0
## How much one sound disturbs it for each metre too loud.
@export var touchiness := 0.034
@export var forgetting := 0.05
## Seconds for which it listens to where a stone fell.
@export var distracted_for := 7.0
@export var first_warning := 0.35
@export var last_warning := 0.7

## 0 asleep, 1 awake.
var stir := 0.0
## How loud the breath is now, 0 to 1.
var loudness := 0.0

var _phase := Phase.EMPTY
var _time := 0.0
var _quiet_for := 0.0
var _distracted := 0.0
var _warnings := 0
var _breaths := 0
var _is_awake := false
var _breath: AudioStreamPlayer3D
var _holds_breath_for := 0.0


func _ready() -> void:
	Events.noise_made.connect(_on_noise_made)
	_breath = Audio.loop(&"sleeper_breath", self)
	# The sound begins with the air going in, and so does the clock.
	_phase = Phase.IN


func _physics_process(delta: float) -> void:
	if _is_awake:
		return
	_holds_breath_for -= delta
	if _breath != null:
		_breath.stream_paused = _holds_breath_for > 0.0
	if _holds_breath_for <= 0.0:
		_time += delta
	if _time >= _length():
		_time = 0.0
		_next_phase()
	_distracted -= delta
	_quiet_for += delta
	if _quiet_for > 2.0:
		stir = maxf(stir - forgetting * delta, 0.0)
		if stir < first_warning * 0.5:
			_warnings = 0
	var share := _time / _length()
	var is_moving_air := _phase == Phase.IN or _phase == Phase.OUT
	loudness = sin(share * PI) if is_moving_air and _holds_breath_for <= 0.0 else 0.0
	if skin != null:
		skin.set_instance_shader_parameter(&"breath", _fullness(share))
		skin.set_instance_shader_parameter(&"stir", stir)
	if underlight != null:
		underlight.light_energy = lerpf(
			underlight_energy.x, underlight_energy.y, _fullness(share) + stir * 0.4
		)


## What a sound may measure, in metres, without disturbing it at this moment.
func allowance() -> float:
	var now := lerpf(hears_in_silence, hears_in_breath, minf(loudness * 1.6, 1.0))
	return now * (1.9 if _distracted > 0.0 else 1.0)


## For the moment when nothing has to be quiet any more.
func wake_up() -> void:
	is_listening = false
	_is_awake = true
	stir = 1.0
	if _breath != null:
		_breath.stop()
	Audio.sfx(&"sleeper_stirs", self, 6.0)
	Events.camera_shaken.emit(0.7, global_position)


func _next_phase() -> void:
	_phase = ((_phase + 1) % Phase.size()) as Phase
	match _phase:
		Phase.IN:
			_breaths += 1
			if _breaths % _CAPTION_EVERY == 1 and is_listening:
				Speech.caption(&"caption.sleeper", self)
		Phase.OUT:
			if dust != null:
				dust.restart()


func _length() -> float:
	match _phase:
		Phase.IN:
			return draws
		Phase.FULL:
			return holds
		Phase.OUT:
			return lets_go
	return rests


func _fullness(share: float) -> float:
	match _phase:
		Phase.IN:
			return smoothstep(0.0, 1.0, share)
		Phase.FULL:
			return 1.0
		Phase.OUT:
			return 1.0 - smoothstep(0.0, 1.0, share)
	return 0.0


func _on_noise_made(at: Vector3, radius: float, source: Node) -> void:
	if not is_listening or _is_awake:
		return
	var distance := global_position.distance_to(at)
	if distance > reach:
		return
	var heard := radius * clampf(1.25 - distance / reach, 0.0, 1.1)
	var excess := heard - allowance()
	if source is Stone:
		_distracted = distracted_for
		excess *= 0.45
	if excess <= 0.0:
		return
	_quiet_for = 0.0
	stir = minf(stir + excess * touchiness * Balance.detection_speed(), 1.0)
	_judge()


func _judge() -> void:
	if stir >= 1.0:
		_is_awake = true
		woke.emit()
	elif stir >= last_warning and _warnings < 2:
		_warn(2)
	elif stir >= first_warning and _warnings < 1:
		_warn(1)


## The breath stops. That is worse than any noise it could make.
func _warn(warning: int) -> void:
	_warnings = warning
	_holds_breath_for = 1.1 * warning
	Audio.sfx(&"sleeper_stirs", self)
	Events.camera_shaken.emit(0.18 * warning, global_position)
	stirred.emit(warning)
