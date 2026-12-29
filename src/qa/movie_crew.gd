class_name MovieCrew
extends Node
## Takes moving pictures of what the autopilot plays, with the game's own sound, for a trailer.
## Started with [code]--movie=FROM,UNTIL[/code] together with [code]--autoplay[/code] and the
## engine's own [code]--write-movie FILE[/code]; see tools/media/trailer.py.
##
## The engine writes a frame for every step of the game from its very start. Until a little before
## FROM nothing is drawn, so that costs next to nothing; one line on the console says which frames
## are the wanted ones.

## Seconds of drawing before FROM, in which fog, smoke and the eye's adaptation settle.
const _RUN_UP := 0.8

var _from := 0.0
var _until := 0.0
var _clock := 0.0
var _first_frame := -1


func _ready() -> void:
	var line := CommandLine.current()
	_from = line.movie[0]
	_until = line.movie[1]
	_draw_world(false)


func _process(_delta: float) -> void:
	_clear_the_view()


func _physics_process(delta: float) -> void:
	if Game.chapter == null or Game.chapter.player == null:
		return
	_clock += delta
	if _clock >= _from - _RUN_UP:
		_draw_world(true)
	if _clock >= _from and _first_frame < 0:
		_first_frame = Engine.get_process_frames()
	if _clock >= _until:
		print("MOVIE %s" % JSON.stringify([_first_frame, Engine.get_process_frames()]))
		get_tree().quit(0)


func _draw_world(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	get_viewport().disable_3d = not on


## A trailer shows the Land, not the display, which shows itself again whenever it has something to
## say. Subtitles are a setting and stay one.
func _clear_the_view() -> void:
	for interface: Interface in get_tree().root.find_children("*", "Interface", true, false):
		interface.hud.visible = false
