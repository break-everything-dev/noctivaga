extends Episode
## The pass out of the vale, where the true Word reaches him for the first time since the Tower.

@export var pass_top: StoryArea
@export var exit: StoryArea
@export var naani: AetherSource


func _prepare() -> void:
	pass_top.reached.connect(_on_pass_top_reached)
	exit.reached.connect(func() -> void: chapter.finish())


func _on_pass_top_reached() -> void:
	Audio.hush(0.6, 1.2)
	await chapter.pause_for(1.0)
	naani.send_call()
	Speech.caption(&"caption.word_faint", naani)
	await chapter.pause_for(1.6)
	Audio.hush(0.0, 4.0)
	Game.prepare_next()
	await chapter.tell_once(&"thread")
	chapter.aim_for(&"objective.follow_word")
	chapter.teach(&"tutorial.compass_word")
