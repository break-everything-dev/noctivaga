class_name BindingBook
extends RefCounted
## Changes what a button does: looks for conflicts, and keeps keyboard and pad apart so that
## rebinding one never touches the other.

## Actions that may share a button because they are never wanted at the same moment.
const _MAY_SHARE: Dictionary[StringName, Array] = {
	&"hand": [&"interact"],
	&"interact": [&"hand"],
}
## Only heard during scenes, when nothing else is.
const _ONLY_IN_SCENES := &"skip"


static func key_of(action: StringName) -> StringName:
	return StringName(Settings.BINDING_PREFIX + action)


static func action_of(key: StringName) -> StringName:
	return StringName(String(key).trim_prefix(Settings.BINDING_PREFIX))


## The action that already uses this button and cannot share it, or empty.
static func conflict(action: StringName, event: InputEvent) -> StringName:
	if action == _ONLY_IN_SCENES:
		return &""
	var wanted := InputBindings.event_to_text(event)
	for spec in Settings.describe():
		if spec["type"] != "binding":
			continue
		var other := action_of(spec["key"] as StringName)
		if other in [action, _ONLY_IN_SCENES] or other in _MAY_SHARE.get(action, []):
			continue
		for used in Glyph.events_of(other, Glyph.is_pad_event(event)):
			if InputBindings.event_to_text(used) == wanted:
				return other
	return &""


## Gives the button to [param action], in place of whatever that action had on the same side.
static func bind(action: StringName, event: InputEvent) -> void:
	var is_pad := Glyph.is_pad_event(event)
	var events := Glyph.events_of(action, not is_pad)
	events.append(event)
	_store(action, events)


## Takes a button away from an action and leaves its others.
static func release(action: StringName, event: InputEvent) -> void:
	var unwanted := InputBindings.event_to_text(event)
	var left: Array[InputEvent] = []
	for used in InputMap.action_get_events(action):
		if InputBindings.event_to_text(used) != unwanted:
			left.append(used)
	_store(action, left)


## The name of an action as the options call it.
static func label_of(action: StringName) -> String:
	for spec in Settings.describe():
		if spec["key"] == key_of(action):
			return spec["label"]
	return String(action)


static func _store(action: StringName, events: Array[InputEvent]) -> void:
	Settings.set_value(key_of(action), InputBindings.to_text(events))
