shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Moss-bushes, dead shrubs and ash grass. Vertex colour: r occlusion, g sway, b random.
// The light that passes through the fringe is what makes a bush readable against a fire.

#include "res://src/world/materials/night_common.gdshaderinc"

global uniform vec4 nv_wind;
global uniform vec4 nv_player;

uniform sampler2D sprigs : filter_linear_mipmap, repeat_disable;
uniform bool textured = false;
uniform vec3 root_colour : source_color = vec3(0.10, 0.105, 0.10);
uniform vec3 tip_colour : source_color = vec3(0.34, 0.345, 0.32);
uniform vec3 through_colour : source_color = vec3(0.30, 0.27, 0.22);
uniform float sway : hint_range(0.0, 1.0) = 0.12;
uniform float push : hint_range(0.0, 1.0) = 0.25;
uniform float cutoff : hint_range(0.0, 1.0) = 0.33;

varying float vary;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vary = nv_hash12(origin.xz * 1.7);
	float bend = COLOR.g * COLOR.g;
	float gust = nv_noise2(world.xz * 0.11 - nv_wind.xy * TIME * 0.9);
	float flutter = sin(TIME * (2.1 + COLOR.b * 1.7) + COLOR.b * 40.0 + world.x);
	vec2 lean = nv_wind.xy * (nv_wind.z * (0.35 + gust * 1.3) + flutter * 0.10 * nv_wind.w);
	vec3 offset = vec3(lean.x, 0.0, lean.y) * sway * bend;
	// Whoever walks through parts the stems.
	vec3 away = world - nv_player.xyz;
	away.y *= 0.4;
	float near = 1.0 - smoothstep(0.0, nv_player.w * 1.8, length(away));
	offset += normalize(vec3(away.x, -0.15, away.z) + 1e-4) * near * push * bend;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world + offset, 1.0)).xyz;
}

void fragment() {
	float shade = COLOR.r;
	float cover = 1.0;
	if (textured) {
		vec4 texel = UV.x < -0.5 ? vec4(0.22, 0.0, 0.2, 1.0) : texture(sprigs, UV);
		cover = texel.a;
		shade *= mix(0.45, 1.35, texel.r);
		// Keep thin twigs alive in the smaller mips.
		cover *= 1.0 + max(0.0, textureQueryLod(sprigs, UV).x) * 0.16;
		// In the small mips a sprig fills its card. Feather the rim, or the bush turns to shards.
		if (UV.x > -0.5) {
			float across = abs(fract(UV.x * 4.0) - 0.5) * 2.0;
			cover *= smoothstep(1.0, 0.55, across + (1.0 - UV.y) * (1.0 - UV.y) * 0.45) * smoothstep(0.0, 0.10, UV.y);
		}
		ALPHA = cover;
		ALPHA_SCISSOR_THRESHOLD = cutoff;
	}
	vec3 colour = mix(root_colour, tip_colour, clamp(shade, 0.0, 1.0));
	ALBEDO = colour * mix(0.75, 1.2, vary);
	BACKLIGHT = through_colour * clamp(COLOR.g * 1.2, 0.0, 1.0);
	ROUGHNESS = 1.0;
	AO = clamp(COLOR.r * 1.3, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
