extends SceneTree
## Loads every character and prints what a scene can rely on: size, bones, clips and loops.
##
##   godot --headless --path . --script tools/art/check_models.gd [-- --only=naani,mirdath]

const _BONES := ["head", "hand_r", "hand_l", "spine_top"]
const _BEASTS := ["night_hound", "silent_one"]


func _initialize() -> void:
	var only := PackedStringArray()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	var failed := false
	for folder in DirAccess.get_directories_at("res://assets/models"):
		var path := "res://assets/models/%s/%s.glb" % [folder, folder]
		if ResourceLoader.exists(path) and (only.is_empty() or only.has(folder)):
			failed = not _check(folder, path) or failed
	quit(1 if failed else 0)


func _check(model: String, path: String) -> bool:
	var body := (load(path) as PackedScene).instantiate() as Node3D
	var skeletons := body.find_children("*", "Skeleton3D", true, false)
	var players := body.find_children("*", "AnimationPlayer", true, false)
	if skeletons.is_empty() or players.is_empty():
		push_error("%s has no skeleton or no clips" % model)
		return false
	var box := AABB()
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		box = box.merge(mesh.get_aabb())
	var clips := players[0] as AnimationPlayer
	var names := PackedStringArray()
	for clip in clips.get_animation_list():
		var loops := clips.get_animation(clip).loop_mode != Animation.LOOP_NONE
		names.append("%s%s %.2f" % [clip, " (loop)" if loops else "", clips.get_animation(clip).length])
	print("%s: %s, %d bones, %d clips" % [model, box.size.snapped(Vector3.ONE * 0.01), skeletons[0].get_bone_count(), names.size()])
	print("    ", ", ".join(names))
	var missing := _BONES.filter(func(bone: String) -> bool: return skeletons[0].find_bone(bone) < 0)
	body.free()
	if not missing.is_empty() and not _BEASTS.has(model):
		push_error("%s lacks the bones %s" % [model, missing])
		return false
	return true
