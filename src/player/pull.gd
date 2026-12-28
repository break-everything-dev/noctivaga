class_name Pull
extends Node
## What the House of Silence does to him: a drift of steps and eyes, and dread.
##
## The pull bends the controls but never takes them away; turning from it, the light of the
## spinning Diskos and an answered Word all weaken it.

## Share of the pull left while the Diskos spins.
@export_range(0.0, 1.0) var spin_shelter := 0.25
## Seconds the true Word breaks the hold.
@export var word_shelter_time := 6.0
## How far a pull of 1 pushes the steps when he stands still.
@export_range(0.0, 1.0) var idle_drift := 0.35
## Degrees per second a pull of 1 turns the view.
@export var view_drift := 26.0

var dread := 0.0

var _direction := Vector3.ZERO
var _strength := 0.0
var _sheltered_for := 0.0

@onready var _player := owner as Player


func _ready() -> void:
	Events.word_sent.connect(_on_word_sent)


func _physics_process(delta: float) -> void:
	_sheltered_for = maxf(_sheltered_for - delta, 0.0)
	var strength := current_strength()
	if strength > 0.0 and not _player.is_locked():
		var wanted := atan2(-_direction.x, -_direction.z)
		var error := angle_difference(_player.camera.yaw(), wanted)
		# Strongest when he looks away; gone once he faces it.
		var turn := clampf(error, -1.0, 1.0) * deg_to_rad(view_drift) * strength
		_player.camera.nudge(turn * delta)


func set_dread(amount: float) -> void:
	var clean := clampf(amount, 0.0, 1.0)
	if not is_equal_approx(clean, dread):
		dread = clean
		Events.dread_changed.emit(dread)


func set_pull(direction: Vector3, strength: float) -> void:
	_direction = Vector3(direction.x, 0.0, direction.z).normalized()
	_strength = maxf(strength, 0.0)


## The pull after everything that shelters him from it.
func current_strength() -> float:
	if _sheltered_for > 0.0:
		return 0.0
	return _strength * (spin_shelter if _player.diskos.spinning else 1.0)


## Adds the pull to the direction the player asks for.
func bend(asked: Vector3) -> Vector3:
	var strength := current_strength()
	if strength <= 0.0 or _player.is_locked():
		return asked
	return (asked + _direction * strength * idle_drift).limit_length(1.0)


func _on_word_sent(_at: Vector3, true_word: bool, source: Node) -> void:
	if true_word and source == _player:
		_sheltered_for = word_shelter_time
