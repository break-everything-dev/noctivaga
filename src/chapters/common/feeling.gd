class_name Feeling
## What a scene says about faces, in one line each. Somebody without a living face (a stand-in, a
## figure in a closed helmet) simply shows nothing, so scenes need not ask.

const _FACE := "res://src/core/face/face.gd"
const _EYES := "BetweenTheEyes"


static func smile(who: Node, amount: float, seconds: float = 1.2) -> void:
	var face := _of(who)
	if face != null:
		face.call(&"smile_to", amount, seconds)


static func worry(who: Node, amount: float, seconds: float = 1.0) -> void:
	var face := _of(who)
	if face != null:
		face.call(&"worry_to", amount, seconds)


## They look at each other: their heads turn, and their eyes meet.
static func meet(one: Node3D, other: Node3D) -> void:
	watch(one, other)
	watch(other, one)


## Only [param who] looks; the other may not know it.
static func watch(who: Node3D, target: Node3D) -> void:
	if who is Player:
		(who as Player).head_look(eyes_of(target))
	elif who is Extra:
		(who as Extra).look_at_somebody(eyes_of(target))
	var face := _of(who)
	if face != null:
		face.call(&"watch", target)


## A point between somebody's eyes that goes with his head, or himself if he has none.
static func eyes_of(who: Node3D) -> Node3D:
	var found := who.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return who
	var bones := found[0] as Skeleton3D
	var before := bones.get_node_or_null(_EYES) as Node3D
	if before != null:
		return before.get_child(0) as Node3D
	var head := BoneAttachment3D.new()
	head.name = _EYES
	head.bone_name = "head"
	bones.add_child(head)
	var eyes := Marker3D.new()
	eyes.position = Vector3(0.0, 0.10, 0.09)
	head.add_child(eyes)
	return eyes


static func _of(who: Node) -> Object:
	if who == null or not ResourceLoader.exists(_FACE):
		return null
	return (load(_FACE) as GDScript).call(&"of", who) as Object
