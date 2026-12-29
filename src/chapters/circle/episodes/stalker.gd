extends Episode
## Something follows him into the first trough. The old man sees it in the Glass before he does.
##
## One Humpt Man on his way to the bones by the gap. Ways past him: the moss on the left, while he
## goes by; a stone, to send him off; the light of the Diskos, or its edge, if nothing else helps.

## Metres at which he has come close, and to which he must have gone again.
const _NEAR := 13.0
const _GONE := 15.0
const _SHAPE_AFTER := 3.0

@export var warning: StoryArea
@export var man: HumptMan
@export var errand: CreatureErrand
## What the old man would rather he did not look round at.
@export var shape: HugeShape

var _was_near := false


func _prepare() -> void:
	warning.reached.connect(_on_warning_reached)


## He is not there before the old man has seen him.
func _wake() -> void:
	if not chapter.has_told(&"ch2_080"):
		man.set_dormant(true)


func _on_warning_reached() -> void:
	man.set_dormant(false)
	errand.set_out()
	Audio.sfx(&"humpt_grunt", man)
	await chapter.say_once(&"ch2_080")
	await chapter.say_once(&"ch2_090")
	await chapter.pause_for(_SHAPE_AFTER)
	shape.seen.connect(func() -> void: chapter.say_once(&"spotted_02"))
	shape.cross()


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_awake or chapter.has_told(&"ch2_100"):
		return
	var is_calm := not chapter.player.hunters.is_any()
	# Killed or driven off, he is taken away after a while.
	if not is_instance_valid(man):
		if is_calm:
			_say_that_he_is_gone()
		return
	if man.is_dormant():
		return
	var distance := man.distance_to(chapter.player.global_position)
	if distance < _NEAR:
		if not _was_near:
			chapter.teach(&"tutorial.noise")
		_was_near = true
	if _was_near and is_calm and (distance > _GONE or not man.is_alive()):
		_say_that_he_is_gone()


func _say_that_he_is_gone() -> void:
	chapter.say_once(&"ch2_100")
	chapter.close_beat(&"tower_warns")
