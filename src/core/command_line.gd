class_name CommandLine
extends RefCounted
## What was asked for after [code]--[/code] on the command line. Parsing only; [Game] acts on it.
##
## Both [code]--name=value[/code] and [code]--name value[/code] work.

const HELP := "res://data/text/command_line_help.txt"

const FLAGS: PackedStringArray = [
	"list-settings",
	"reset-settings",
	"wipe-progress",
	"autoplay",
	"watch",
	"version",
	"help",
]
const VALUES: PackedStringArray = [
	"chapter", "checkpoint", "set", "autoplay-speed", "manner", "film", "movie", "shots", "out"
]

static var _current: CommandLine

var chapter: StringName = &""
var checkpoint: StringName = &""
var settings: Dictionary[StringName, String] = {}
var autoplay_speed := 1.0
## Which kind of player the autopilot is, see [AutopilotManner].
var manner: StringName = &""
## Seconds between stills, and optionally the first and last second to film. See [FilmCrew].
var film := PackedFloat64Array()
## First and last second of a moving picture. See [MovieCrew].
var movie := PackedFloat64Array()
var shots := ""
var out := ""
## Problems in plain words. The game prints them and quits instead of guessing.
var errors := PackedStringArray()

var _flags := PackedStringArray()


func _init(arguments: PackedStringArray = []) -> void:
	var index := 0
	while index < arguments.size():
		var argument := arguments[index].trim_prefix("--")
		var option := argument.get_slice("=", 0)
		index += 1
		if option in FLAGS:
			_flags.append(option)
		elif option in VALUES:
			var value := argument.trim_prefix(option + "=")
			if not argument.contains("="):
				value = arguments[index] if index < arguments.size() else ""
				index += 1
			_take(option, value)
		else:
			errors.append("Unknown option: %s" % arguments[index - 1])


## The command line this process was started with.
static func current() -> CommandLine:
	if _current == null:
		_current = CommandLine.new(OS.get_cmdline_user_args())
	return _current


func has_flag(flag: String) -> bool:
	return flag in _flags


## True for test and capture runs, which must not touch the player's files or window.
func is_automated() -> bool:
	return has_flag("autoplay") or not shots.is_empty()


func _take(option: String, value: String) -> void:
	if value.is_empty():
		errors.append("--%s needs a value" % option)
		return
	match option:
		"chapter":
			chapter = value
		"checkpoint":
			checkpoint = value
		"set":
			_take_setting(value)
		"autoplay-speed":
			autoplay_speed = clampf(value.to_float(), 0.25, 16.0)
		"manner":
			manner = StringName(value)
		"film":
			film = value.split_floats(",")
		"movie":
			movie = value.split_floats(",")
			if movie.size() != 2 or movie[1] <= movie[0]:
				errors.append("--movie needs FROM,UNTIL in seconds, got: %s" % value)
		"shots":
			shots = value
		"out":
			out = value


func _take_setting(value: String) -> void:
	if value.contains("="):
		settings[StringName(value.get_slice("=", 0))] = value.substr(value.find("=") + 1)
	else:
		errors.append("--set needs key=value, got: %s" % value)
