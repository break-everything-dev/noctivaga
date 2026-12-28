extends Fork
## The first call, which has no beat in it at all. How he takes it is remembered.

const FOLLOWED := &"followed_first_call"
const REFUSED := &"refused_first_call"

var _is_answered := false


func _prepare() -> void:
	super()
	followed.connect(_on_followed)
	refused.connect(_on_refused)


func _tested() -> void:
	_on_refused()


func _on_followed() -> void:
	if _is_answered:
		return
	_is_answered = true
	chapter.set_flag(FOLLOWED)
	await chapter.tell_once(&"first_call_followed")
	_show_the_thread()


func _on_refused() -> void:
	if _is_answered:
		return
	_is_answered = true
	chapter.set_flag(REFUSED)
	await chapter.tell_once(&"first_call_refused")
	_show_the_thread()


func _show_the_thread() -> void:
	true_voice.send_call()
	Speech.caption(&"caption.word_faint", true_voice)
	await chapter.pause_for(2.0)
	await chapter.tell_once(&"true_thread")
	chapter.teach(&"tutorial.compass_word")
