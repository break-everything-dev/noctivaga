@tool
class_name Mood
extends Resource
## How a stretch of the Night Land looks: air, sky, and the faint light that has no source.
##
## Moods live in data/world/moods and are applied by a [NightSky], which can blend between two.
## Rule of thumb: the sky at the horizon must stay lighter than the ground in front of it,
## because silhouettes against that band are what gives the darkness its depth.

@export_group("Loom")
## Light with no source, from everywhere. Never zero outside chapter 4.
@export var ambient_colour := Color(0.42, 0.48, 0.58)
@export_range(0.0, 2.0) var ambient_energy := 1.5
## The faint directional light that models the land. Direction it comes FROM: degrees
## clockwise from north, and degrees above the horizon.
@export var loom_colour := Color(0.70, 0.76, 0.88)
@export_range(0.0, 2.0) var loom_energy := 0.55
@export_range(-180.0, 360.0) var loom_bearing := 320.0
@export_range(2.0, 90.0) var loom_height := 24.0

@export_group("Air")
@export var fog_colour := Color(0.20, 0.215, 0.25)
## Metres at which the haze is at its thickest, and how much of a thing it can take. Below 1,
## so that a mountain ten kilometres away still stands there as a shape.
@export var fog_reach := 900.0
@export_range(0.0, 1.0) var fog_most := 0.72
## Below 1 the haze starts close by; above 1 the near ground stays clear.
@export_range(0.2, 3.0) var fog_curve := 0.7
## Fog pools below this height.
@export var fog_height := -40.0
@export_range(0.0, 1.0) var fog_height_density := 0.0
@export_range(0.0, 0.2) var volume_density := 0.005
@export var volume_albedo := Color(0.75, 0.76, 0.80)
## Own light of the air, so that fog never turns black. Keep it very low.
@export var volume_glow := Color(0.03, 0.034, 0.042)
## Lets the lit air lie in front of the sky as well. For gorges and other closed places, where
## the sky would otherwise show as a dark hole between bright walls.
@export var air_before_sky := false
@export_range(-0.9, 0.9) var volume_anisotropy := 0.35
## Ground mist: 0 none, 1 thick. Drawn as soft sheets that work on every preset.
@export_range(0.0, 1.0) var mist := 0.35
@export var mist_colour := Color(0.27, 0.285, 0.32)

@export_group("Sky")
@export var zenith := Color(0.045, 0.050, 0.065)
@export var horizon := Color(0.42, 0.44, 0.50)
@export_range(0.0, 1.0) var vapour := 0.5
## Far glows on the horizon, at most 6. xyzw = bearing in degrees, half width, height above
## the horizon, both in degrees, and brightness.
@export var glows: Array[Vector4] = []
@export var glow_colours: Array[Color] = []
## Seconds between far fires that silhouette the horizon; 0 for never.
@export var flare_every := 24.0
@export var flare_colour := Color(1.0, 0.42, 0.16)

@export_group("Particles")
@export_range(0.0, 1.0) var ash := 0.5
@export_range(0.0, 1.0) var embers := 0.0
@export var wind := Vector2(0.8, 0.6)
@export_range(0.0, 1.0) var wind_strength := 0.35

@export_group("Lens")
@export_range(0.1, 4.0) var exposure := 1.0
@export_range(0.0, 2.0) var bloom := 0.5
@export_range(0.5, 1.6) var contrast := 1.0


## A mood part of the way from this one to [param other]. Used for slow changes of weather.
func mixed(other: Mood, amount: float) -> Mood:
	var out := duplicate() as Mood
	for property: Dictionary in get_property_list():
		if not (property["usage"] as int) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var key := property["name"] as StringName
		var from: Variant = get(key)
		var to: Variant = other.get(key)
		if from is float or from is Color or from is Vector2:
			out.set(key, lerp(from, to, amount))
		elif amount >= 0.5:
			out.set(key, to)
	return out
