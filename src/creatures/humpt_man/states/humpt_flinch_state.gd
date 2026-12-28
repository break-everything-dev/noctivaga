class_name HumptFlinchState
extends HumptState
## Light in his eyes: an arm goes up, he cries out and backs away until it is dark again.

## Metres at which someone who follows him into the light gets struck after all.
const _CORNERED := 2.6
const _CORNERED_AFTER := 1.6
const _MOST_TIME := 7.0

var _light_from := Vector3.ZERO
var _until_step := 0.0


func enter(_message: Dictionary = {}) -> void:
	man.animator.play(&"flinch_light", 0.0, 0.08)
	man.voice(&"humpt_cry")
	_find_light()
	# Light that comes at him comes from somebody.
	if man.senses.state < Senses.Awareness.SEEKING:
		man.senses.alert(_light_from, 0.6)


func exit() -> void:
	man.animator.stop_action()


func think(_passed: float) -> void:
	_find_light()
	var dazzle := man.dazzle()
	var is_dark := dazzle < tuning.shuns_light and man.state_time > tuning.flinch_time
	if is_dark or man.state_time > _MOST_TIME:
		go_by_awareness()
		return
	var player := man.wanderer()
	if player == null or man.band == null or man.state_time < _CORNERED_AFTER:
		return
	if man.distance_to(player.global_position) < _CORNERED and man.senses.is_target_visible:
		man.rush(player)


func physics_tick(delta: float) -> void:
	var to_light := man.offset_to(_light_from)
	if to_light.is_zero_approx():
		to_light = man.mover.forward()
	var hurry := smoothstep(0.15, 0.7, man.state_time)
	man.mover.sidle(-to_light.normalized() * tuning.retreat_speed * hurry, to_light, delta)


func _find_light() -> void:
	var light := LightField.brightest_at(man.global_position + Vector3.UP * 1.1)
	if light != null:
		_light_from = light.global_position
