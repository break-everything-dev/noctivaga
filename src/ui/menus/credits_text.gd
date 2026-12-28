class_name CreditsText
extends RefCounted
## Reads the part of Markdown that CREDITS.md uses and turns it into plain lines.

enum Kind { HEADING, TEXT, DETAIL }


class Line:
	var kind := Kind.TEXT
	var text := ""


static func read(markdown: String) -> Array[Line]:
	var lines: Array[Line] = []
	var is_open := false
	for raw in markdown.split("\n"):
		var text := raw.strip_edges()
		if text.is_empty() or text.begins_with("|--") or text.begins_with("|:") or text == "---":
			is_open = false
			continue
		var kind := Kind.TEXT
		if text.begins_with("#"):
			kind = Kind.HEADING
			text = text.lstrip("# ")
		elif text.begins_with("- ") or text.begins_with("* "):
			kind = Kind.DETAIL
			text = text.substr(2)
		elif text.begins_with("|"):
			kind = Kind.DETAIL
			text = _join_cells(text)
		elif is_open:
			# A paragraph may run over several lines of the file.
			lines[-1].text += " " + _plain(text)
			continue
		is_open = kind != Kind.HEADING and not raw.begins_with("|")
		var line := Line.new()
		line.kind = kind
		line.text = _plain(text)
		lines.append(line)
	return lines


## Links become their words, and marks for emphasis go.
static func _plain(text: String) -> String:
	text = RegEx.create_from_string("\\[([^\\]]+)\\]\\([^)]*\\)").sub(text, "$1", true)
	text = RegEx.create_from_string("<(https?://[^>]+)>").sub(text, "$1", true)
	return RegEx.create_from_string("\\*\\*|__|`").sub(text, "", true)


static func _join_cells(row: String) -> String:
	var cells := PackedStringArray()
	for cell in row.trim_prefix("|").trim_suffix("|").split("|"):
		if not cell.strip_edges().is_empty():
			cells.append(cell.strip_edges())
	return ", ".join(cells)
