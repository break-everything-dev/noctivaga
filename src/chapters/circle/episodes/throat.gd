extends Episode
## The Throat: a cleft with no light in it at all. Here he learns what the Diskos costs.
##
## Small eyes watch from the foot of the walls. They do nothing but be there, and go out when the
## light comes. At the narrow end waits one lean old Night-Hound that no pack would have: the one
## fight that everybody has, and everybody can win.

const _DARK_FOR := 3.5
## While he learns it the light costs a third, and never the last quarter.
const _THRIFT := 0.33
const _LEAST := 26.0
const _LEAN := Vector3(0.82, 0.94, 0.95)

@export var mouth: StoryArea
@export var middle: StoryArea
## Where the first baying comes from, when it is over.
@export var far_away: Node3D
@export var pack: HoundPack

var _has_growled := false


func _prepare() -> void:
	mouth.reached.connect(_on_mouth_reached)
	middle.reached.connect(_on_middle_reached)
	Events.attack_telegraphed.connect(_on_attack_announced)
	pack.broken.connect(_on_hound_beaten)


func _wake() -> void:
	chapter.player.diskos.thrift = _THRIFT
	chapter.player.diskos.least = _LEAST
	pack.is_relentless = true
	for hound in pack.hounds:
		hound.set_dormant(true)
		(hound.get_node(^"Model").get_child(0) as Node3D).scale = _LEAN


func _exit_tree() -> void:
	if chapter != null and is_instance_valid(chapter.player):
		chapter.player.diskos.thrift = 1.0
		chapter.player.diskos.least = 0.0


func _on_mouth_reached() -> void:
	await chapter.pause_for(_DARK_FOR)
	chapter.tell_once(&"diskos_lit")


func _on_middle_reached() -> void:
	Audio.sfx(&"hound_growl", pack)
	Speech.caption(&"caption.hound_growl", pack)
	for hound in pack.hounds:
		hound.set_dormant(false)
	chapter.tell_once(&"hounds")
	await chapter.pause_for(1.6)
	for hound in pack.hounds:
		hound.senses.alert(chapter.player.global_position, 1.0)


## The lesson comes with the first growl, when there is something to use it on.
func _on_attack_announced(creature: Node3D, _seconds: float) -> void:
	if not _has_growled and creature in pack.hounds:
		_has_growled = true
		chapter.teach(&"tutorial.fight")


func _on_hound_beaten() -> void:
	chapter.player.diskos.thrift = 1.0
	chapter.player.diskos.least = 0.0
	await chapter.pause_for(2.5)
	Speech.bark(&"after_fight", chapter.player)
	await chapter.pause_for(3.5)
	Audio.sfx(&"hound_howl", far_away)
	Speech.caption(&"caption.hound_bay", far_away)
	chapter.teach(&"tutorial.charge")
