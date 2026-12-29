@tool
extends EditorScenePostImport
## Runs when a character's .glb is imported: lays the light that catches on its edges over every
## material, so that no scene has to think of it. Named in the .glb.import files as import script.
##
## It is a next pass and not the overlay of the mesh: a scene may want the overlay for itself, and
## copies of a material keep their next pass.

const _RIM := "res://src/core/look/rim.tres"


func _post_import(scene: Node) -> Object:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for surface in mesh.get_surface_count():
			mesh.surface_get_material(surface).next_pass = load(_RIM) as Material
	return scene
