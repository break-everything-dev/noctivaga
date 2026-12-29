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
## Seconds he has to read the lesson before the first attack can begin.
const _TIME_TO_READ := 2.2
const _LONGEST_LINE := 6.0
const _LEAN := Vector3(0.82, 0.94, 0.95)

@export var mouth: StoryArea
@export var middle: StoryArea
## Where the first baying comes from, when it is over.
@export var far_away: Node3D
@export var pack: HoundPack

var _has_howled := false


func _prepare() -> void:
	mouth.reached.connect(_on_mouth_reached)
	middle.reached.connect(_on_middle_reached)
	pack.howled.connect(_on_howled)
	pack.broken.connect(_on_hound_beaten)


func _wake() -> void:
	chapter.player.diskos.thrift = _THRIFT
	chapter.player.diskos.least = _LEAST
	pack.is_relentless = true
	pack.calls_others = false
	for hound in pack.hounds:
		hound.set_dormant(true)
		(hound.get_node(^"Model").get_child(0) as Node3D).scale = _LEAN


func _exit_tree() -> void:
	if chapter != null and is_instance_valid(chapter.player):
		chapter.player.diskos.thrift = 1.0
		chapter.player.diskos.least = 0.0
		chapter.player.murmurs.enabled = true


func _on_mouth_reached() -> void:
	await chapter.pause_for(_DARK_FOR)
	chapter.tell_once(&"diskos_lit")


func _on_middle_reached() -> void:
	Audio.sfx(&"hound_growl", pack)
	Speech.caption(&"caption.hound_growl", pack)
	for hound in pack.hounds:
		hound.set_dormant(false)
	# Nobody can fight for the first time and listen to a story.
	chapter.player.murmurs.enabled = false
	var waited := 0.0
	while waited < 1.2 or (Speech.is_speaking() and waited < _LONGEST_LINE):
		await chapter.pause_for(0.2)
		waited += 0.2
	for hound in pack.hounds:
		hound.senses.alert(chapter.player.global_position, 1.0)


## The lesson comes with the howl: from then on it hunts him, and it takes its time.
func _on_howled(_at: Vector3) -> void:
	if not _has_howled:
		_has_howled = true
		chapter.teach(&"tutorial.fight")
		pack.hold_back(_TIME_TO_READ)


func _on_hound_beaten() -> void:
	chapter.player.diskos.thrift = 1.0
	chapter.player.diskos.least = 0.0
	chapter.player.murmurs.enabled = true
	await chapter.pause_for(2.5)
	await chapter.tell_once(&"hounds")
	await chapter.pause_for(1.5)
	Audio.sfx(&"hound_howl", far_away)
	Speech.caption(&"caption.hound_bay", far_away)
	chapter.teach(&"tutorial.charge")
