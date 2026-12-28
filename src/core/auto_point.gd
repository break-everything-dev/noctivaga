class_name AutoPoint
extends Marker3D
## One step of an [AutoPath]: where to go, how, and what to do on arrival.

enum Gait { JOG, WALK, SPRINT, CROUCH, DARK_CROUCH }
enum Action {
	NONE,
	CROUCH,  ## Go down and stay down until a later point asks for another gait.
	SPIN,  ## Wake the Diskos.
	STOP_SPIN,  ## Let it rest.
	WAIT,  ## Stand for [member seconds].
	WAIT_DARK,  ## Stand until the light has gone from the next stretch.
	WAIT_FLAG,  ## Stand until the chapter sets [member flag].
	INTERACT,  ## Use whatever is in reach.
	THROW,  ## Throw a stone towards the next point.
	WORD,  ## Listen and send the Word, by rhythm if the story asks for it.
	STRIKE,
	ROAR,
	HAND,  ## Take the companion's hand.
}

@export var gait := Gait.JOG
@export var action := Action.NONE
## Metres (flat) at which the point counts as reached.
@export var arrive_radius := 1.2
## For WAIT; for the others, how long to wait after the action.
@export var seconds := 0.0
## For WAIT_FLAG: a key in [member Chapter.state].
@export var flag: StringName = &""
## Seconds the autopilot may take to get here before the run counts as stalled.
@export var patience := 60.0
