class_name LastRoad
extends StagedChapter
## Epilogue: the Last Road through the Country of Silence, and the gate in the Underground Fields.
##
## Two places far apart, so only one of them is ever loaded. Each is a scene of its own with its
## cameras, marks and path, and tells its half of the story in [code]play()[/code].

const _VALLEY := "res://src/chapters/last_road/valley.tscn"
const _FIELDS := "res://src/chapters/last_road/fields.tscn"

const _EVENING := Color(0.98, 0.78, 0.48)
const _DUSK := Color(0.16, 0.11, 0.06)

var _part: Node3D


func begin(checkpoint: StringName) -> void:
	_part = (load(_FIELDS if checkpoint == &"fields" else _VALLEY) as PackedScene).instantiate()
	add_child(_part)
	auto_path = _part.get_node(^"Stage/AutoPath") as AutoPath
	super(checkpoint)
	player.arm(false)
	player.dress(&"wanderer_plain")
	player.murmurs.enabled = false
	_part.call(&"play", self, checkpoint)


## The colour that covers the change from the valley to the Fields: the evening that he is going to,
## and not white, after ten minutes in the dark. It is as strong as the player allows flashes to be.
static func evening() -> Color:
	var strength := clampf(Settings.get_value(&"comfort.flashes") as float, 0.0, 1.0)
	return _DUSK.lerp(_EVENING, strength)


## From the light on the Road into the light of the Fields. The warm light stays over the change.
func go_to_the_fields() -> void:
	SaveGame.write(&"fields", chapter_id, state)
	Game.goto_chapter(chapter_id, &"fields")
