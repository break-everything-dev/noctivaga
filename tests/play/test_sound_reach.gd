extends GutTest
## What is too far away to be heard takes nothing from what can be heard.

var _heard: Array[StringName] = []


func before_each() -> void:
	_heard = []
	Audio.sounded.connect(_on_sounded)
	watch_signals(Events)
	var ear := Camera3D.new()
	add_child_autofree(ear)
	ear.make_current()


func after_each() -> void:
	Audio.sounded.disconnect(_on_sounded)


func _on_sounded(id: StringName) -> void:
	_heard.append(id)


func test_a_sound_beyond_its_reach_is_neither_played_nor_captioned() -> void:
	Audio.sfx(&"stone_rock", Vector3(0, 0, -400))
	assert_eq(_heard, [] as Array[StringName])
	assert_signal_not_emitted(Events, "captioned")
	Audio.sfx(&"stone_rock", Vector3(0, 0, -30))
	assert_eq(_heard, [&"stone_rock"] as Array[StringName])
	assert_signal_emitted(Events, "captioned")


func test_a_node_is_heard_from_where_it_is_and_the_rest_from_nowhere() -> void:
	var far := Node3D.new()
	add_child_autofree(far)
	far.global_position = Vector3(500, 0, 0)
	Audio.sfx(&"hound_step", far)
	Audio.sfx(&"ui_accept")
	assert_eq(_heard, [&"ui_accept"] as Array[StringName])
