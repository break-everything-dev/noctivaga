class_name VastMesh
extends MeshInstance3D
## A mesh kilometres away. The camera's far plane would drop it, so its box is stretched to
## hold the camera; the shader (vast.gdshaderinc) then keeps it from being clipped.

const EVERYWHERE := AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)


func _init() -> void:
	custom_aabb = EVERYWHERE
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ignore_occlusion_culling = true
