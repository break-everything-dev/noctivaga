shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Elms and hedges. Leaves redden, thin out and are gone; the black branches stay.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/meadow/meadow_common.gdshaderinc"

global uniform vec4 nv_wind;

uniform sampler2D leaves : filter_linear_mipmap, repeat_disable;
uniform vec3 deep : source_color = vec3(0.10, 0.17, 0.055);
uniform vec3 bright : source_color = vec3(0.34, 0.42, 0.13);
uniform vec3 rust : source_color = vec3(0.50, 0.21, 0.07);
uniform vec3 bark : source_color = vec3(0.24, 0.20, 0.165);
uniform float sway = 0.5;

varying float tone;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tone = nv_hash12(MODEL_MATRIX[3].xz);
	float gust = nv_noise2(world.xz * 0.05 - nv_wind.xy * TIME * 0.8);
	float leafy = 1.0 - step(0.9, COLOR.a);
	vec3 push = vec3(nv_wind.x, 0.0, nv_wind.y) * (gust - 0.3) * nv_wind.z * COLOR.g * sway;
	push += vec3(sin(TIME * 2.7 + COLOR.b * 50.0), sin(TIME * 3.3 + COLOR.b * 31.0), cos(TIME * 2.9 + COLOR.b * 77.0)) * 0.05 * leafy * COLOR.g * sway;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world + push, 1.0)).xyz;
}

void fragment() {
	bool wood = COLOR.a > 0.9;
	if (wood) {
		float groove = nv_noise2(vec2(UV.x * 26.0, UV.y * 3.0)) * 0.6 + nv_noise2(vec2(UV.x * 60.0, UV.y * 9.0)) * 0.4;
		ALBEDO = mix(bark * mix(0.45, 1.2, groove), vec3(0.03), nv_ashen(0.5) * 0.8) * COLOR.r;
	} else {
		vec4 texel = texture(leaves, UV);
		// Leaves fall one card at a time.
		float gone = step(COLOR.b, smoothstep(0.45, 0.86, nv_age) * 1.05);
		ALPHA = texel.a * (1.0 + max(0.0, textureQueryLod(leaves, UV).x) * 0.25) * (1.0 - gone);
		ALPHA_SCISSOR_THRESHOLD = 0.4;
		float shade = texel.r * 1.25 * COLOR.r;
		vec3 living = mix(deep, bright, clamp(shade * mix(0.7, 1.15, COLOR.b), 0.0, 1.0)) * mix(0.85, 1.12, tone);
		vec3 colour = nv_age_colour(living, rust * mix(0.5, 1.2, texel.g), COLOR.b * 0.6);
		ALBEDO = colour * mix(0.55, 1.1, texel.r);
		BACKLIGHT = colour * vec3(0.9, 0.95, 0.40) * (0.42 * (1.0 - nv_ashen(COLOR.b)));
	}
	ROUGHNESS = 0.9;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.4;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
