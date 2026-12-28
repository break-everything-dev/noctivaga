class_name RegionData
extends Resource
## The numbers behind a [Region], one sample per metre, kept on the CPU for look-ups.

@export var size := Vector2i(256, 256)
## Row by row from the north-west corner, (size.x + 1) * (size.y + 1) samples.
@export var heights: PackedFloat32Array
@export var surfaces: PackedByteArray
@export var covers: PackedByteArray
## Path id to PackedVector3Array, in region space.
@export var paths: Dictionary[StringName, PackedVector3Array] = {}


func bounds() -> Rect2:
	return Rect2(Vector2(size) * -0.5, Vector2(size))


func height(x: float, z: float) -> float:
	var u := clampf(x + size.x * 0.5, 0.0, size.x - 0.001)
	var v := clampf(z + size.y * 0.5, 0.0, size.y - 0.001)
	var i := int(u)
	var j := int(v)
	var row := size.x + 1
	var at := j * row + i
	var top := lerpf(heights[at], heights[at + 1], u - i)
	var bottom := lerpf(heights[at + row], heights[at + row + 1], u - i)
	return lerpf(top, bottom, v - j)


func normal(x: float, z: float) -> Vector3:
	var dx := height(x + 0.5, z) - height(x - 0.5, z)
	var dz := height(x, z + 0.5) - height(x, z - 0.5)
	return Vector3(-dx, 1.0, -dz).normalized()


func surface(x: float, z: float) -> int:
	return surfaces[_cell(x, z)]


func cover(x: float, z: float) -> float:
	return covers[_cell(x, z)] / 255.0


func _cell(x: float, z: float) -> int:
	var i := clampi(roundi(x + size.x * 0.5), 0, size.x)
	var j := clampi(roundi(z + size.y * 0.5), 0, size.y)
	return j * (size.x + 1) + i
