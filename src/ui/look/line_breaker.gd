class_name LineBreaker
extends RefCounted
## Breaks words into lines. Pure arithmetic on widths, shared by prompts and subtitles.


## Breaks where a line is full. Returns one [Vector2i] (first word, word after the last) per line.
static func fill(widths: PackedFloat32Array, space: float, limit: float) -> Array[Vector2i]:
	var lines: Array[Vector2i] = []
	var first := 0
	var length := 0.0
	for index in widths.size():
		var longer := length + widths[index] + (space if index > first else 0.0)
		if index > first and longer > limit:
			lines.append(Vector2i(first, index))
			first = index
			longer = widths[index]
		length = longer
	if first < widths.size():
		lines.append(Vector2i(first, widths.size()))
	return lines


## The same number of lines, but of nearly equal length: two short lines are read faster than a
## long one with a lonely word beneath it.
static func balance(widths: PackedFloat32Array, space: float, limit: float) -> Array[Vector2i]:
	var lines := fill(widths, space, limit)
	if lines.size() < 2:
		return lines
	var low := 0.0
	var high := limit
	for step in 12:
		var middle := (low + high) / 2.0
		var tighter := fill(widths, space, middle)
		if tighter.size() <= lines.size() and widest(widths, space, tighter) <= middle:
			high = middle
			lines = tighter
		else:
			low = middle
	return lines


static func length(widths: PackedFloat32Array, space: float, line: Vector2i) -> float:
	var sum := space * maxi(line.y - line.x - 1, 0)
	for index in range(line.x, line.y):
		sum += widths[index]
	return sum


static func widest(widths: PackedFloat32Array, space: float, lines: Array[Vector2i]) -> float:
	var most := 0.0
	for line in lines:
		most = maxf(most, length(widths, space, line))
	return most
