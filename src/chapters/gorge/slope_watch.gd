class_name SlopeWatch
extends Node
## What the light of the Diskos calls on the Slope.
##
## While it spins in the dark, something far off stirs, then answers, then comes. There is time to
## think better of it at every step; and those who would rather fight may.

## It stirs: the first warning.
signal stirred
signal came

@export var pack: HoundPack
## Seconds of light before the first warning, and before they come.
@export var patience := 3.0
@export var limit := 9.0
## Seconds of darkness that make up for one of light.
@export var forgetting := 0.6
## Metres from him at which they arrive.
@export var distance := 34.0
@export var region: Region

var player: Player
var is_watching := false

var _light := 0.0
var _has_stirred := false
var _has_come := false


func _ready() -> void:
	Events.player_ready.connect(func(who: Node3D) -> void: player = who as Player)
	_sleep.call_deferred()


func _physics_process(delta: float) -> void:
	if player == null or not is_watching or _has_come:
		return
	if player.diskos.spinning:
		_light += delta
	else:
		_light = maxf(_light - delta * forgetting, 0.0)
	if _light >= limit:
		_come()
	elif _light >= patience and not _has_stirred:
		_has_stirred = true
		Audio.sfx(&"hound_howl", player.global_position + _from_where() * 60.0)
		Speech.caption(&"caption.hound_howl")
		stirred.emit()
	elif _light <= 0.0:
		_has_stirred = false


func _sleep() -> void:
	for hound in pack.hounds:
		hound.set_dormant(true)


func _come() -> void:
	_has_come = true
	var place := player.global_position + _from_where() * distance
	place.y = region.height_at(place) + 0.5
	pack.global_position = place
	for hound in pack.hounds:
		var spot := place + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
		spot.y = region.height_at(spot) + 0.3
		hound.place_at(Transform3D(Basis.IDENTITY, spot))
		hound.set_dormant(false)
		hound.senses.alert(player.global_position, 1.0)
	came.emit()


## Uphill, from behind him, where the way he came is known to be open ground.
func _from_where() -> Vector3:
	return Vector3.BACK
