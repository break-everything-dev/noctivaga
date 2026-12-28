class_name RedoubtChapter
extends StagedChapter
## Chapter 1, the Last Redoubt: the watch in the Tower, a voice out of the dark, the nights of
## talking, and the way out through the Great Gate.
##
## Unlike the chapters out in the Land this one is a chain of scenes. Each is an [Episode] with a
## [code]play()[/code] that returns when it is over, and begins at the checkpoint of its number.

@export var scenes: Array[Episode] = []


func begin(checkpoint: StringName) -> void:
	super(checkpoint)
	player.murmurs.idle_set = &"idle_redoubt"
	player.tension.enabled = false
	player.arm(false)
	player.dress(&"wanderer_plain")
	player.allow(&"sprint", false)
	player.allow(&"throw", false)
	_play_from(maxi(checkpoint_ids().find(checkpoint), 0))


func _play_from(first: int) -> void:
	var order := checkpoint_ids()
	for index in range(first, scenes.size()):
		(find_children("*", "Checkpoint", true, false)[index] as Checkpoint).reach()
		set_flag(StringName("at_%s" % order[index]))
		@warning_ignore("redundant_await")
		await scenes[index].call(&"play")
		if not is_inside_tree():
			return
	finish()


## Waits for somebody to use something.
func until_used(spot: Interactable) -> void:
	spot.enabled = true
	await spot.used
	spot.enabled = false
