class_name Stamina
extends Node
## Breath for sprinting and dodging. It is never shown as a number: he breathes harder.

signal emptied

var current := 0.0
## Empty and not yet recovered enough to sprint.
var is_winded := false

var _tuning: PlayerTuning
var _rested_for := 0.0


func _ready() -> void:
	_tuning = (owner as Player).tuning
	current = _tuning.stamina


func _physics_process(delta: float) -> void:
	_rested_for += delta
	if _rested_for >= _tuning.stamina_delay:
		_set_current(minf(current + _tuning.stamina_recovery * delta, _tuning.stamina))
	if is_winded and current >= _tuning.second_wind:
		is_winded = false


func ratio() -> float:
	return current / _tuning.stamina


## Uses some up. A dodge is always granted with the last breath, so he is never stuck.
func spend(amount: float) -> void:
	_rested_for = 0.0
	_set_current(maxf(current - amount, 0.0))
	if current <= 0.0 and not is_winded:
		is_winded = true
		emptied.emit()


func _set_current(amount: float) -> void:
	if amount != current:
		current = amount
		Events.stamina_changed.emit(ratio())
