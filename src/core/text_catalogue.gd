class_name TextCatalogue
extends RefCounted
## Loads every player-facing word from [code]data/text/*.json[/code] into the engine's own
## translation server.
##
## Each file is one flat dictionary of id to text. After this, [code]tr(&"menu.resume")[/code]
## works everywhere and a Label whose text is an id translates itself, which also leaves the door
## open for other languages.

const FOLDER := "res://data/text"
const LOCALE := "en"


static func install() -> void:
	var translation := Translation.new()
	translation.locale = LOCALE
	for path in JsonFile.list(FOLDER):
		var texts := JsonFile.read_dictionary(path)
		for id: String in texts:
			translation.add_message(id, texts[id] as String)
	TranslationServer.add_translation(translation)


## The text for [param id], or an empty string. Use where a missing text must stay silent.
static func find(id: StringName) -> String:
	var text := String(TranslationServer.translate(id))
	return text if text != String(id) else ""
