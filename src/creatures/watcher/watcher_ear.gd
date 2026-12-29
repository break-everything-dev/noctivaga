class_name WatcherEar
extends Node3D
## The hearing of the Watcher of the North-East. Place it before the great ear, 60 to 150 metres
## from where he walks; the numbers are made for that.
##
## Every noise the player makes stirs it, by loudness and distance. It forgets, but slowly. The
## chapter listens to the thresholds; the [member monument] follows [member quiver] and
## [member attention].

## It has begun to listen.
signal uneasy
## The ear quivers: one more noise like that.
signal quivering
## The Land wakes. What that means is up to the chapter.
signal woken
## It has calmed down again below the first threshold.
signal calmed
## Sent when the stir has changed enough to matter.
signal stir_changed(stir: float)

enum Alertness { ASLEEP, UNEASY, QUIVERING, AWAKE }

const _LEAST_CHANGE := 0.01

@export var tuning: WatcherTuning
## Off, it hears nothing. The chapter turns it on when the walk beneath it begins.
@export var is_listening := true
## The hill itself, which then shows what the ear hears. Optional.
@export var monument: Watcher

## From 0 (it sleeps) to 1 (it wakes).
var stir := 0.0
var alertness := Alertness.ASLEEP
## The stir as the ear shows it: smoothed, with a jolt at each noise.
var quiver := 0.0
## Where it is listening to.
var attention := Vector3.ZERO

var _quiet_for := 0.0
var _heard_at := Vector3.ZERO
var _reported := 0.0
var _jolt := 0.0


func _ready() -> void:
	if tuning == null:
		tuning = load("res://data/tuning/creatures/watcher.tres")
	attention = global_position - global_basis.z * 50.0
	_heard_at = attention
	Events.noise_made.connect(_on_noise_made)


func _process(delta: float) -> void:
	_jolt = move_toward(_jolt, 0.0, delta * 0.7)
	quiver = lerpf(quiver, clampf(stir + _jolt, 0.0, 1.0), 1.0 - exp(-delta / tuning.follow_time))
	attention = attention.lerp(_heard_at, 1.0 - exp(-delta / tuning.turn_time))
	if monument != null:
		monument.stir = quiver
		monument.ear_target = attention


func _physics_process(delta: float) -> void:
	_quiet_for += delta
	if _quiet_for > tuning.patience and alertness != Alertness.AWAKE:
		stir = maxf(stir - tuning.forgetting * delta, 0.0)
		_judge()


## How much one noise would stir it.
func weight_of(at: Vector3, radius: float) -> float:
	var distance := global_position.distance_to(at)
	var nearness := 1.0 / (1.0 + pow(distance / tuning.half_distance, 2.0))
	return tuning.gain * pow(radius / tuning.reference_noise, tuning.loudness_power) * nearness


## Stirs it to at least this much at once, for something that happens in the vale by itself.
func disturb(amount: float, at: Vector3) -> void:
	if alertness == Alertness.AWAKE:
		return
	stir = maxf(stir, minf(amount, 1.0))
	_jolt = 0.35
	_quiet_for = 0.0
	_heard_at = at
	_judge()


## Lets it settle after it woke, for a chapter that carries on instead of starting again.
func settle() -> void:
	stir = tuning.after_waking
	alertness = Alertness.UNEASY if stir >= tuning.uneasy_at else Alertness.ASLEEP
	_report()


func _on_noise_made(at: Vector3, radius: float, source: Node) -> void:
	if not is_listening or alertness == Alertness.AWAKE or radius <= 0.0:
		return
	if source != null and source.is_in_group(Creature.GROUP):
		return
	var weight := weight_of(at, radius) * Balance.detection_speed()
	if source is Stone or source is HurledStone:
		weight *= tuning.stone_share
	elif source is Player and radius >= tuning.startling_noise:
		stir = maxf(stir, tuning.startled_to * Balance.detection_speed())
		attention = attention.lerp(at, 0.5)
	stir = minf(stir + weight, 1.0)
	_jolt = minf(_jolt + weight * 2.0, 0.35)
	_quiet_for = 0.0
	_heard_at = at
	_judge()


func _judge() -> void:
	var before := alertness
	match alertness:
		Alertness.ASLEEP:
			if stir >= tuning.uneasy_at:
				alertness = Alertness.UNEASY
				uneasy.emit()
		Alertness.UNEASY:
			if stir >= tuning.quiver_at:
				alertness = Alertness.QUIVERING
				Audio.sfx(&"watcher_ear", global_position)
				quivering.emit()
			elif stir < tuning.uneasy_at - tuning.slack:
				alertness = Alertness.ASLEEP
				calmed.emit()
		Alertness.QUIVERING:
			if stir >= 1.0:
				alertness = Alertness.AWAKE
				Audio.sfx(&"watcher_wake", global_position)
				woken.emit()
			elif stir < tuning.quiver_at - tuning.slack:
				alertness = Alertness.UNEASY
	if absf(stir - _reported) >= _LEAST_CHANGE or alertness != before:
		_report()


func _report() -> void:
	_reported = stir
	stir_changed.emit(stir)
