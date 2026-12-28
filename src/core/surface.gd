class_name Surface
extends RefCounted
## What the ground is made of, for steps, stones and dust.
##
## In order: a method [code]surface_at(position)[/code] on the body (terrain with several kinds of
## ground), metadata [code]surface[/code], or the [code]resource_name[/code] of its physics
## material.

const DEFAULT := &"ash"


static func of(ground: CollisionObject3D, at: Vector3) -> StringName:
	if ground == null:
		return DEFAULT
	if ground.has_method(&"surface_at"):
		return ground.call(&"surface_at", at)
	if ground.has_meta(&"surface"):
		return StringName(str(ground.get_meta(&"surface")))
	if ground is StaticBody3D:
		var material := (ground as StaticBody3D).physics_material_override
		if material != null and not material.resource_name.is_empty():
			return StringName(material.resource_name)
	return DEFAULT
