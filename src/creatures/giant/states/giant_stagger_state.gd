class_name GiantStaggerState
extends GiantState
## The Roar in his skull. He holds his head and reels, and there is time to be elsewhere.


func enter(_message: Dictionary = {}) -> void:
	giant.voice(&"giant_reel")
	giant.animator.play(&"stagger", tuning.reel_time, 0.15)


func exit() -> void:
	super()
	giant.animator.stop_action()


func physics_tick(delta: float) -> void:
	giant.mover.stand(delta)
	if giant.state_time >= tuning.reel_time:
		# He has lost the thread, and has to look for it again.
		giant.senses.forget()
		giant.senses.alert(giant.senses.last_known, 0.6)
		go(&"Search")
