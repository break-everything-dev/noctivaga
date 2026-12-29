class_name RedoubtChapter
extends StagedChapter
## Chapter 1, the Last Redoubt: the watch in the Tower, a voice out of the dark, the nights of
## talking, and the way out through the Great Gate.
##
## Unlike the chapters out in the Land this one is a chain of scenes. Each is an [Episode] with a
## [code]play()[/code] that returns when it is over, and names the checkpoint it begins at.

@export var scenes: Array[Episode] = []


func begin(checkpoint: StringName) -> void:
	super(checkpoint)
	player.murmurs.idle_set = &"idle_redoubt"
	player.tension.enabled = false
	player.arm(false)
	player.dress(&"wanderer_plain")
	player.allow(&"sprint", false)
	player.allow(&"throw", false)
	_play_from(index_of_scene(checkpoint))


## Index of the scene that begins at this checkpoint; the first one if there is none.
func index_of_scene(checkpoint: StringName) -> int:
	return maxi(
		scenes.find_custom(func(scene: Episode) -> bool: return scene.begins_at == checkpoint), 0
	)


func _play_from(first: int) -> void:
	for scene: Episode in scenes.slice(first):
		checkpoint_at(scene.begins_at).reach()
		set_flag(StringName("at_%s" % scene.begins_at))
		@warning_ignore("redundant_await")
		await scene.call(&"play")
		if not is_inside_tree():
			return
	finish()


## Waits for somebody to use something.
func until_used(spot: Interactable) -> void:
	spot.enabled = true
	await spot.used
	spot.enabled = false
