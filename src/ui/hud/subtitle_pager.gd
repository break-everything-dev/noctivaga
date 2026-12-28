class_name SubtitlePager
extends RefCounted
## Cuts a spoken line into pages of at most two lines and gives each its share of the time.

const LINES := 2
## A page may be ended early at a comma or a full stop if at least this much of it is filled.
const _EARLIEST_END := 0.5
const _RESTS := ".,;:?!…"
## The shorter of two lines is at least this long, as a share of the longer.
const _LEAST_BALANCE := 0.5


## Returns a list of pages; a page is a list of one or two lines of text.
static func paginate(
	text: String, font: Font, font_size: int, limit: float
) -> Array[PackedStringArray]:
	var words := text.replace("\n", " ").split(" ", false)
	var space := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var widths := PackedFloat32Array()
	for word in words:
		widths.append(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var pages: Array[PackedStringArray] = []
	var first := 0
	while first < words.size():
		var end := _page_end(words, widths, space, limit, first)
		var lines := PackedStringArray()
		var part := widths.slice(first, end)
		for line in _break_well(words.slice(first, end), part, space, limit):
			lines.append(" ".join(words.slice(first + line.x, first + line.y)))
		pages.append(lines)
		first = end
	return pages


## Seconds for each page: as long as it takes to say that many letters.
static func timings(pages: Array[PackedStringArray], seconds: float) -> PackedFloat32Array:
	var letters := PackedFloat32Array()
	var sum := 0.0
	for page in pages:
		letters.append(maxf("".join(page).length(), 1.0))
		sum += letters[-1]
	for index in letters.size():
		letters[index] *= seconds / sum
	return letters


## Two lines of nearly equal length, unless the speaker rests close by: then the line ends there.
static func _break_well(
	words: PackedStringArray, widths: PackedFloat32Array, space: float, limit: float
) -> Array[Vector2i]:
	var lines := LineBreaker.balance(widths, space, limit)
	if lines.size() != LINES:
		return lines
	var best := lines
	var best_share := _LEAST_BALANCE
	for index in range(1, words.size()):
		if not _RESTS.contains(words[index - 1].right(1)):
			continue
		var candidate: Array[Vector2i] = [Vector2i(0, index), Vector2i(index, words.size())]
		var upper := LineBreaker.length(widths, space, candidate[0])
		var lower := LineBreaker.length(widths, space, candidate[1])
		var share := minf(upper, lower) / maxf(upper, lower)
		if maxf(upper, lower) <= limit and share > best_share:
			best = candidate
			best_share = share
	return best


## The word after the last one of the page that starts at [param first].
static func _page_end(
	words: PackedStringArray, widths: PackedFloat32Array, space: float, limit: float, first: int
) -> int:
	var lines := LineBreaker.fill(widths.slice(first), space, limit)
	if lines.size() <= LINES:
		return words.size()
	var full := first + lines[LINES - 1].y
	for end in range(full, first + ceili((full - first) * _EARLIEST_END), -1):
		if _RESTS.contains(words[end - 1].right(1)):
			return end
	return full
