@tool
extends EditorScenePostImport
## Runs when a character's .glb is imported: lays the light that catches on its edges over every
## mesh, so that no scene has to think of it. Named in the .glb.import files as import script.

const _RIM := "res://src/core/look/rim.tres"


func _post_import(scene: Node) -> Object:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = load(_RIM) as Material
	return scene
