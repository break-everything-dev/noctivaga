class_name Feeling
## What a scene says about faces, in one line each. Somebody without a living face (a stand-in, a
## figure in a closed helmet) simply shows nothing, so scenes need not ask.

const _FACE := "res://src/core/face/face.gd"


static func smile(who: Node, amount: float, seconds: float = 1.2) -> void:
	var face := _of(who)
	if face != null:
		face.call(&"smile_to", amount, seconds)


static func worry(who: Node, amount: float, seconds: float = 1.0) -> void:
	var face := _of(who)
	if face != null:
		face.call(&"worry_to", amount, seconds)


## Their eyes meet. With null for one of them the other looks about again.
static func meet(one: Node3D, other: Node3D) -> void:
	for pair: Array in [[one, other], [other, one]]:
		var face := _of(pair[0] as Node)
		if face != null:
			face.call(&"watch", pair[1])


static func _of(who: Node) -> Object:
	if who == null or not ResourceLoader.exists(_FACE):
		return null
	return (load(_FACE) as GDScript).call(&"of", who) as Object
