class_name HumptStillState
extends HumptState
## The Fountain is high, and he is a rock. Only his head follows, very slowly.

const _STIR_DELAY := Vector2(0.15, 0.9)

var _stir_in := -1.0


func enter(_message: Dictionary = {}) -> void:
	_stir_in = -1.0
	man.animator.play(&"crouch_hide", 0.0, 0.2)
	man.animator.look_at(null)


func exit() -> void:
	man.animator.stop_action()


func think(_passed: float) -> void:
	if man.band.must_be_still():
		_stir_in = -1.0
	elif _stir_in < 0.0:
		# Not all at once: one shuffles, then another.
		_stir_in = randf_range(_STIR_DELAY.x, _STIR_DELAY.y)


func physics_tick(delta: float) -> void:
	man.mover.stand(delta)
	if _stir_in > 0.0:
		_stir_in -= delta
		if _stir_in <= 0.0:
			go_by_awareness()
