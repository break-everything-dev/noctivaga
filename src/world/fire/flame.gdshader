shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A tongue of flame on an upright card that turns towards the camera about its own axis.
// The shape is torn from two scrolling noises, so no two cards ever agree.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float energy : hint_range(0.0, 40.0) = 7.0;
uniform float speed : hint_range(0.0, 6.0) = 1.5;
uniform float ragged : hint_range(0.0, 2.0) = 1.0;
// 0 burns red-gold; 1 burns the blue of gas.
uniform float gas : hint_range(0.0, 1.0) = 0.0;
uniform float soft = 0.35;
instance uniform float height : hint_range(0.0, 1.5) = 1.0;
instance uniform float seed = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 forward = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(forward.z, 0.0, -forward.x);
	float width = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 world = centre + side * VERTEX.x * width + vec3(0.0, 1.0, 0.0) * VERTEX.y * tall * height;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = UV.x * 2.0 - 1.0;
	float time = TIME * speed + seed * 13.7;
	float lick = nv_fbm2(vec2(across * 1.6 + seed * 5.0, up * 2.2 - time));
	float fine = nv_noise2(vec2(across * 5.0 - seed * 3.0, up * 6.0 - time * 2.1));
	across += (lick - 0.47) * up * 1.9 * ragged;
	float width = mix(0.62, 0.05, pow(up, 0.75)) * (0.75 + fine * 0.5);
	float body = 1.0 - smoothstep(width * 0.35, width, abs(across));
	float torn = smoothstep(up * 1.05 - 0.28, up * 1.05 + 0.12, lick + 0.22 * fine);
	float heat = body * torn * smoothstep(0.0, 0.10, up);
	float inner = heat * (1.0 - up * 0.65);
	vec3 red = nv_fire(0.18 + inner * 0.62);
	vec3 blue = mix(vec3(0.02, 0.10, 0.55), vec3(0.30, 0.65, 1.0), inner) + vec3(0.7, 0.8, 0.9) * pow(inner, 4.0) * 0.8;
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	ALBEDO = mix(red, blue, gas) * tint * energy * inner;
	ALPHA = heat * smoothstep(0.0, soft, gap);
}
