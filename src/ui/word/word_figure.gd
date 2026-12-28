class_name WordFigure
extends RefCounted
## The shape of a rhythm, drawn on a dial or unrolled into a row.
##
## One turn of the dial is one length of the figure, so the beats of the true Word stand at 0, 90,
## 135 and 180 degrees and the empty left half is the wait. Every call has a silhouette that can be
## learned: the true Word is three heavy marks and a light one, a hollow call lacks the light one, a
## stumbling call has two, and a mute call leaves the dial bare.
##
## [member bend] runs from 1 (the dial) to 0 (the row). In between, the dial opens like a spring,
## which shows that both are the same thing.

## Length and thickness of a mark as shares of [member unit].
const _HEAVY := Vector2(0.44, 0.17)
const _LIGHT := Vector2(0.25, 0.06)

## Radius of the dial.
var radius := 48.0
## Length of the whole figure when unrolled, the wait included.
var row_length := 960.0
## The marks of the row are cut as large as those of a dial with this radius.
var row_unit := 56.0
var bend := 1.0
## Where the dial's centre, or the middle of the beaten part of the row, comes to stand.
var origin := Vector2.ZERO


## The point at [param share] of the figure (0 to 1), moved outwards by [param out] pixels.
func point(share: float, out := 0.0) -> Vector2:
	var angle := TAU * bend * share
	var length := lerpf(row_length, TAU * radius, bend)
	var along := length * share
	var place: Vector2
	if bend < 0.001:
		place = Vector2(along, 0.0)
	else:
		var turn_radius := length / (TAU * bend)
		place = Vector2(sin(angle), 1.0 - cos(angle)) * turn_radius
	# The dial turns about its centre; the row is centred on its beaten half.
	var start := Vector2(-row_length * 0.25, 0.0).lerp(Vector2(0.0, -radius), bend)
	return origin + start + place + Vector2(sin(angle), -cos(angle)) * out


## Direction away from the centre, or upwards from the row.
func outward(share: float) -> Vector2:
	var angle := TAU * bend * share
	return Vector2(sin(angle), -cos(angle))


## The line the marks stand on. [param ripple] makes it tremble like a voice without a beat.
func paint_line(
	item: CanvasItem,
	from: float,
	to: float,
	color: Color,
	width := 2.0,
	ripple := 0.0,
	phase := 0.0
) -> void:
	var steps := maxi(ceili((to - from) * 96.0), 2)
	var points := PackedVector2Array()
	for step in steps + 1:
		var share := lerpf(from, to, float(step) / steps)
		points.append(point(share, ripple * sin(share * TAU * 12.0 + phase)))
	item.draw_polyline(points, color, width, true)


## A mark for one beat. A hollow outline is a place where a beat belongs, a solid one is a beat.
func paint_mark(
	item: CanvasItem, share: float, weight: float, color: Color, solid := true, grow := 1.0
) -> void:
	var shape := _HEAVY if weight > 0.7 else _LIGHT
	var unit := lerpf(row_unit, radius, bend) * grow
	var out := outward(share)
	var side := out.orthogonal()
	var low := point(share, -shape.x * unit * 0.42)
	var high := point(share, shape.x * unit * 0.58)
	var half := shape.y * unit / 2.0
	var corners: PackedVector2Array = [
		low - side * half * 0.72, high - side * half, high + side * half, low + side * half * 0.72
	]
	if solid:
		item.draw_colored_polygon(corners, color)
	corners.append(corners[0])
	item.draw_polyline(corners, color, 1.5, true)
