class_name DifficultyScreen
extends MenuScreen
## Three ways to walk. Choosing one goes on at once.

const LEVELS: Array[StringName] = [&"wanderer", &"adventurer", &"lone"]

var _deed: Callable
var _list := RuledList.new()


## [param deed] is called after the choice.
func _init(deed: Callable) -> void:
	super()
	_deed = deed


func _build() -> void:
	add_heading(tr(&"first_run.difficulty"))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 24)
	content.add_child(_list)
	fill(_list, _choose)
	content.add_child(paragraph(tr(&"first_run.done"), &"Quiet"))
	add_scroll(content)
	add_usual_hints()


## Adds the three ways to a list. [param chosen] gets the id of the one that is pressed.
static func fill(list: RuledList, chosen: Callable) -> void:
	for level in LEVELS:
		var item := list.add_item(StringName("difficulty.%s" % level), chosen.bind(level))
		item.detail = item.tr(StringName("difficulty.%s.text" % level))
	list.close_ring()


func first_focus() -> Control:
	return _list.get_child(LEVELS.find(Game.difficulty)) as Control


func _choose(level: StringName) -> void:
	Game.difficulty = level
	closed.emit()
	_deed.call()
