shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled;
// The hide of the Watchers: something between basalt and elephant. Two scales of the rock
// layer give it a surface from a kilometre away and from underneath.
// Vertex colour: r occlusion, g quiver weight (ear), b tone, a eyes.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform sampler2DArray layers_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray layers_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.50, 0.50, 0.55);
uniform float coarse_tile = 74.0;
uniform float fine_tile = 13.0;
uniform float relief : hint_range(0.0, 3.0) = 1.25;
uniform float dust : hint_range(0.0, 1.0) = 0.45;
// 0 asleep for all anyone can tell; 1 it has heard you.
uniform float stir : hint_range(0.0, 1.0) = 0.0;
uniform float ear_height = 280.0;
// The haze of a Mood would turn a hill at 300 m pale and flat. The Watchers stay near black,
// and give way only at the foot and over kilometres.
uniform float haze_reach = 3200.0;
uniform float haze_most : hint_range(0.0, 1.0) = 0.42;
global uniform vec4 nv_haze;
uniform vec3 eye_colour : source_color = vec3(0.62, 0.78, 1.0);

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	vec3 at = VERTEX;
	// It breathes about four times a minute; nobody is ever quite sure.
	float breath = sin(TIME * 0.42) * 0.5 + 0.5;
	at += NORMAL * breath * mix(0.35, 1.2, stir) * smoothstep(0.0, 90.0, at.y) * (1.0 - COLOR.g);
	float tremble = sin(TIME * mix(7.0, 41.0, stir) + at.y * 0.09 + at.x * 0.05);
	float flutter = sin(TIME * mix(3.0, 19.0, stir) + at.x * 0.13 - at.y * 0.06);
	at += NORMAL * (tremble * 1.3 + flutter * 1.9) * COLOR.g * stir * stir * 1.6;
	local_pos = VERTEX;
	local_normal = NORMAL;
	VERTEX = at;
}

vec4 three_sides(sampler2DArray layers, vec3 at, vec3 weight) {
	return texture(layers, vec3(at.zy, 2.0)) * weight.x + texture(layers, vec3(at.xz, 2.0)) * weight.y
		+ texture(layers, vec3(at.xy, 2.0)) * weight.z;
}

vec3 bump_of(vec3 at, vec3 weight) {
	vec2 x = texture(layers_normal, vec3(at.zy, 2.0)).rg * 2.0 - 1.0;
	vec2 y = texture(layers_normal, vec3(at.xz, 2.0)).rg * 2.0 - 1.0;
	vec2 z = texture(layers_normal, vec3(at.xy, 2.0)).rg * 2.0 - 1.0;
	return vec3(0.0, -x.y, x.x) * weight.x + vec3(y.x, 0.0, -y.y) * weight.y + vec3(z.x, -z.y, 0.0) * weight.z;
}

void fragment() {
	vec3 side = normalize(local_normal);
	vec3 weight = pow(abs(side), vec3(4.0));
	weight /= weight.x + weight.y + weight.z;
	float eye_distance = length(VERTEX);
	float close = 1.0 - smoothstep(250.0, 1100.0, eye_distance);
	vec3 coarse = local_pos / coarse_tile;
	vec3 fine = local_pos / fine_tile;
	vec4 rock = three_sides(layers_albedo, coarse, weight);
	float grain = mix(0.5, three_sides(layers_albedo, fine, weight).g * 3.2, close);
	vec3 normal = normalize(side + (bump_of(coarse, weight) * 0.9 + bump_of(fine, weight) * close) * relief);

	float mottle = nv_fbm3(local_pos * 0.021);
	vec3 colour = rock.rgb * tint * mix(0.55, 1.35, mottle) * mix(0.7, 1.2, grain);
	float settled = smoothstep(0.62, 0.92, normal.y + (mottle - 0.5) * 0.4) * dust * (1.0 - COLOR.g);
	colour = mix(colour, ASH_TINT * 0.8, settled);
	float haze = (1.0 - exp(-eye_distance / haze_reach)) * haze_most;
	float foot = smoothstep(26.0, 0.0, local_pos.y) * smoothstep(60.0, 420.0, eye_distance) * 0.55;
	haze = max(haze, foot);
	ALBEDO = colour * mix(0.30, 1.0, COLOR.r) * (1.0 - haze);
	// Deep in the pits, and only when it is stirring, something catches the light of the ring.
	float glint = smoothstep(0.45, 1.0, COLOR.a) * smoothstep(0.55, 1.0, stir);
	EMISSION = eye_colour * glint * (0.35 + 0.15 * sin(TIME * 1.3)) * 0.5 + nv_haze.rgb * haze;
	ROUGHNESS = mix(0.62, 0.95, settled);
	SPECULAR = 0.4;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.55;
	// Light through the thin skin of the ear.
	BACKLIGHT = vec3(0.10, 0.09, 0.10) * COLOR.g;
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * normal, 0.0)).xyz);
}
