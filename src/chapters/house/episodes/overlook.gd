extends Episode
## The pass into the country of the House. The old man's voice breaks off, and there it stands.

@export var top: StoryArea


func _prepare() -> void:
	top.reached.connect(_on_top_reached)


func _on_top_reached() -> void:
	await chapter.tell_once(&"tower_lost")
	Audio.sfx(&"aether_miss")
	chapter.aim_for(&"objective.past_house")
