class_name CreditsText
extends RefCounted
## Reads the part of Markdown that CREDITS.md uses and turns it into plain lines.

enum Kind { HEADING, TEXT, DETAIL }


class Line:
	var kind := Kind.TEXT
	var text := ""


## What stands before the first section is meant for people who work on the game and is left out.
static func read(markdown: String) -> Array[Line]:
	var lines: Array[Line] = []
	var is_open := false
	var rows := markdown.split("\n")
	for index in rows.size():
		var text := rows[index].strip_edges()
		if lines.is_empty() and not text.begins_with("## "):
			continue
		if text.is_empty() or _is_table_furniture(rows, index):
			is_open = false
			continue
		if is_open and not text.left(2) in ["- ", "* ", "##"] and not text.begins_with("|"):
			# A paragraph may run over several lines of the file.
			lines[-1].text += " " + _plain(text)
			continue
		var line := _read_line(text)
		is_open = line.kind != Kind.HEADING and not text.begins_with("|")
		lines.append(line)
	return lines


static func _read_line(text: String) -> Line:
	var line := Line.new()
	if text.begins_with("#"):
		line.kind = Kind.HEADING
		text = text.lstrip("# ")
	elif text.begins_with("- ") or text.begins_with("* "):
		line.kind = Kind.DETAIL
		text = text.substr(2)
	elif text.begins_with("|"):
		# The first column names the source; the others are for whoever looks after the files.
		line.kind = Kind.DETAIL
		text = text.trim_prefix("|").get_slice("|", 0).strip_edges()
	line.text = _plain(text)
	return line


## The rule of a table and the row of titles above it.
static func _is_table_furniture(rows: PackedStringArray, index: int) -> bool:
	for row: int in [index, index + 1]:
		if row < rows.size() and rows[row].strip_edges().begins_with("|-"):
			return rows[index].strip_edges().begins_with("|")
	return false


## Links become their words, and marks for emphasis go.
static func _plain(text: String) -> String:
	text = RegEx.create_from_string("\\[([^\\]]+)\\]\\([^)]*\\)").sub(text, "$1", true)
	text = RegEx.create_from_string("<(https?://[^>]+)>").sub(text, "$1", true)
	return RegEx.create_from_string("\\*\\*|__|`").sub(text, "", true)
