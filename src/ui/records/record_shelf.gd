class_name RecordShelf
extends RefCounted
## Reads the Records from data/codex, once.

const _DATA := "res://data/codex/records.json"
const VOICE := "res://assets/audio/voice/%s.ogg"

static var _records: Array[Dictionary] = []


## All Records in the order of the shelf: by category, then as written.
static func all() -> Array[Dictionary]:
	if _records.is_empty():
		_records.assign(JsonFile.read_array(_DATA))
	return _records


## Categories in the order in which they first appear.
static func categories() -> PackedStringArray:
	var found := PackedStringArray()
	for record in all():
		if record["category"] not in found:
			found.append(record["category"] as String)
	return found


static func find(id: StringName) -> Dictionary:
	for record in all():
		if record["id"] == String(id):
			return record
	return {}


static func title_of(id: StringName) -> String:
	return find(id).get("title", "")


static func count_found() -> int:
	var found := 0
	for record in all():
		if SaveGame.has_record(StringName(record["id"] as String)):
			found += 1
	return found
