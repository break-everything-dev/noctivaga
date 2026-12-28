extends Episode
## The plain of standing stones, and the first Night-Hounds: seen against the sky before they
## see him.
##
## Ways through: the mossy gully in the west, crouched; a stone thrown wide, and across while they
## look; a stand among the stones, where only one can come at a time. And the Road ends any chase,
## for hounds will not go near those who walk there. Running to it has a price of its own.

const _ESCAPE_HINT_AFTER := 7.0

@export var pack: HoundPack
@export var sight: StoryArea
## They turn back when he is north of this.
@export var road_line: Node3D

var _hunted_for := 0.0


func _prepare() -> void:
	sight.reached.connect(_on_sight_reached)
	Events.player_hurt.connect(_on_player_hurt)


func _on_sight_reached() -> void:
	var offset := pack.global_position - chapter.player.global_position
	chapter.flare_behind(offset)
	Audio.sfx(&"hound_howl", pack.global_position)
	await chapter.pause_for(1.4)
	chapter.tell_once(&"hounds")


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_awake or not pack.is_hunting():
		return
	_hunted_for += delta
	if _hunted_for > _ESCAPE_HINT_AFTER:
		chapter.teach(&"tutorial.escape")
	if pack.living() > 1 and chapter.player.diskos.charge > 60.0:
		chapter.teach(&"tutorial.roar")
	if chapter.player.global_position.z < road_line.global_position.z:
		pack.shake(2.0)


func _on_player_hurt(_amount: float, _source: Node) -> void:
	if is_awake:
		chapter.teach(&"tutorial.vigour")
