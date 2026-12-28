class_name WordRhythm
extends Resource
## The beats of a call: the Master-Word itself, or one of the false ones (GDD, section 2.3).
##
## This is the game's one puzzle language, so the exact times live in data and are used alike for
## what is heard, what is drawn and what is judged.

## [code]&"true"[/code], [code]&"mute"[/code], [code]&"hollow"[/code] or
## [code]&"stumbling"[/code].
@export var kind: StringName = &"true"
## Seconds from the start of the figure to each beat.
@export var beats := PackedFloat32Array()
## Weight of each beat: 1 heavy (DOOM), less for light (da).
@export var weights := PackedFloat32Array()
## Seconds until the figure may begin again.
@export var length := 3.6


## Seconds from the first beat to the last.
func span() -> float:
	return beats[-1] if not beats.is_empty() else 0.0


## Indices of the beats after [param from] up to and including [param to], for playing it back.
func beats_between(from: float, to: float) -> PackedInt32Array:
	var due := PackedInt32Array()
	for index in beats.size():
		if beats[index] > from and beats[index] <= to:
			due.append(index)
	return due
