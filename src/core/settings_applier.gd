class_name SettingsApplier
extends RefCounted
## Carries out the settings that concern the engine itself: sound buses, window and frame rate.
##
## Settings that belong to one feature (camera shake, subtitle size) are read by that feature.

const _BUSES: Dictionary[StringName, StringName] = {
	&"audio.master": &"Master",
	&"audio.music": &"Music",
	&"audio.voice": &"Voice",
	&"audio.effects": &"SFX",
	&"audio.ambience": &"Ambience",
	&"audio.aether": &"Aether",
	&"audio.interface": &"UI",
}
const _WINDOW_MODES: Dictionary[String, Window.Mode] = {
	"windowed": Window.MODE_WINDOWED,
	"borderless": Window.MODE_FULLSCREEN,
	"exclusive": Window.MODE_EXCLUSIVE_FULLSCREEN,
}
const _PRESET_SCALE: Dictionary[String, float] = {
	"low": 0.67, "medium": 0.8, "high": 1.0, "ultra": 1.0
}


func apply(key: StringName, values: Dictionary[StringName, Variant], window: Window) -> void:
	if _BUSES.has(key):
		_set_bus_volume(_BUSES[key], values[key] as float)
		if key == &"audio.effects":
			# Creatures are effects to the player, but a bus of their own to the mixer.
			_set_bus_volume(&"Creatures", values[key] as float)
		return
	match key:
		&"audio.mono":
			AudioServer.set_bus_effect_enabled(0, 0, values[key] as bool)
		&"interface.scale":
			window.content_scale_factor = values[key]
		&"video.vsync":
			if not _is_headless():
				DisplayServer.window_set_vsync_mode(
					DisplayServer.VSYNC_ENABLED if values[key] else DisplayServer.VSYNC_DISABLED
				)
		&"video.fps_limit":
			Engine.max_fps = values[key]
		&"video.window_mode":
			if not _is_headless():
				window.mode = _WINDOW_MODES[values[key]]
		&"video.preset", &"video.render_scale":
			var preset := values[&"video.preset"] as String
			window.scaling_3d_scale = (
				_PRESET_SCALE[preset] * (values.get(&"video.render_scale", 1.0) as float)
			)


func _set_bus_volume(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_linear(index, volume)
		AudioServer.set_bus_mute(index, is_zero_approx(volume))


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"
