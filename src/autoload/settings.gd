extends Node
## The player's options: described in [code]data/settings.json[/code], kept in
## [code]user://settings.cfg[/code] and applied the moment they change.
##
## [method describe] is the single source for the options menu and for the command line, so a
## setting that exists can always be reached from both.

signal changed(key: StringName, value: Variant)

const CATALOGUE := "res://data/settings.json"
const PATH := "user://settings.cfg"
const BINDING_PREFIX := "bind."

## Off for automated runs: they start from the defaults, so that every machine sees the same, and
## never overwrite what the player chose.
var persistent := true

var _specs: Dictionary[StringName, Dictionary] = {}
var _values: Dictionary[StringName, Variant] = {}
var _applier := SettingsApplier.new()
var _save_queued := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	persistent = not CommandLine.current().is_automated()
	_read_catalogue()
	if persistent:
		_read_file()
	for key in _values:
		_apply(key)


## The current value. An unknown key is a bug in the caller and is reported as one.
func get_value(key: StringName) -> Variant:
	if not _values.has(key):
		push_error("Unknown setting: %s" % key)
		return null
	return _values[key]


## Sets, applies and saves a value. Numbers are clamped to their range and text from the
## command line is converted. Returns false if the key or the value cannot be used.
func set_value(key: StringName, value: Variant) -> bool:
	if not _specs.has(key):
		return false
	var clean: Variant = _coerce(_specs[key], value)
	if clean == null:
		return false
	if clean == _values[key]:
		return true
	_values[key] = clean
	_apply(key)
	changed.emit(key, clean)
	_queue_save()
	return true


## Puts everything back to its default.
func reset() -> void:
	for key in _specs:
		set_value(key, _specs[key]["default"])


## Every setting in menu order. Fields: key, category, type (bool, int, float, enum, binding),
## default, min, max, step, options, label, text.
func describe() -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	specs.assign(_specs.values())
	return specs


func _read_catalogue() -> void:
	for entry: Dictionary in JsonFile.read_array(CATALOGUE):
		var key := StringName(entry["key"] as String)
		entry["key"] = key
		if entry["type"] == "binding":
			var action := String(key).trim_prefix(BINDING_PREFIX)
			entry["default"] = InputBindings.to_text(InputMap.action_get_events(action))
		_specs[key] = entry
		_values[key] = _coerce(entry, entry["default"])


func _read_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	for key in _specs:
		var section := String(key).get_slice(".", 0)
		var entry := String(key).get_slice(".", 1)
		if file.has_section_key(section, entry):
			var clean: Variant = _coerce(_specs[key], file.get_value(section, entry))
			if clean != null:
				_values[key] = clean


func _queue_save() -> void:
	if persistent and not _save_queued:
		_save_queued = true
		_save.call_deferred()


func _save() -> void:
	_save_queued = false
	var file := ConfigFile.new()
	for key in _values:
		file.set_value(String(key).get_slice(".", 0), String(key).get_slice(".", 1), _values[key])
	var error := SafeFile.write(PATH, file.encode_to_text())
	if error != OK:
		push_warning("Could not save settings: %s" % error_string(error))


func _apply(key: StringName) -> void:
	if String(key).begins_with(BINDING_PREFIX):
		InputBindings.apply(String(key).trim_prefix(BINDING_PREFIX), _values[key] as String)
	else:
		_applier.apply(key, _values, get_window())


func _coerce(spec: Dictionary, value: Variant) -> Variant:
	var text := str(value).strip_edges()
	match spec["type"]:
		"bool":
			if value is bool:
				return value
			if text.to_lower() in ["true", "on", "yes", "1"]:
				return true
			return false if text.to_lower() in ["false", "off", "no", "0"] else null
		"int", "float":
			if not text.is_valid_float():
				return null
			var number := clampf(text.to_float(), spec["min"] as float, spec["max"] as float)
			return roundi(number) if spec["type"] == "int" else number
		"enum":
			return text if text in (spec["options"] as Array) else null
		"binding":
			var events := InputBindings.from_text(text)
			# Half a binding would leave the player without a button he believes he has.
			var is_understood := events.size() == text.split(",", false).size()
			return InputBindings.to_text(events) if is_understood else null
	return null
