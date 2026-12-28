shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// The trembling air over the ring of the Word: many thin voices side by side, each a thread of its
// own height, thinning upwards.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform float power : hint_range(0.0, 2.0) = 0.0;
uniform vec3 colour : source_color = vec3(1.0, 0.80, 0.50);
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;

varying float up;

void vertex() {
	up = UV.y;
}

void fragment() {
	float around = UV.x * 210.0;
	float voice = nv_hash12(vec2(floor(around), 3.0));
	float thread = smoothstep(0.5, 0.1, abs(fract(around) - 0.5));
	float height = 0.25 + 0.75 * voice * (0.75 + 0.25 * sin(TIME * (1.4 + voice * 3.0) + voice * 40.0));
	float rises = 1.0 - UV.y;
	float body = (1.0 - smoothstep(height * 0.35, height, rises)) * mix(0.25, 1.0, thread);
	float veil = 0.16 * (1.0 - smoothstep(0.0, 0.8, rises));
	// Soft where it meets the ground, so that no edge betrays the cylinder.
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float soft = clamp(gap * 1.6, 0.0, 1.0);
	ALBEDO = colour * 1.5;
	ALPHA = clamp((body * 0.5 + veil) * power * soft, 0.0, 1.0);
}
