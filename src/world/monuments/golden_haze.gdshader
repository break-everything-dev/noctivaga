shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
// The glow that a million rooms make in the air round the upper cities.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 gold : source_color = vec3(0.92, 0.70, 0.42);
uniform float energy = 0.16;
uniform float lit : hint_range(0.0, 1.0) = 1.0;
uniform float beat : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 forward = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(forward.z, 0.0, -forward.x);
	vec3 world = centre + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = nv_vast_clip(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(world, 1.0)).xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float roll = nv_fbm2(p * vec2(1.6, 2.4) + vec2(TIME * 0.004, 7.0));
	float body = exp(-dot(p * vec2(1.7, 1.5), p * vec2(1.7, 1.5)) * 1.6) * smoothstep(1.0, 0.6, length(p));
	body *= 0.35 + smoothstep(0.28, 0.72, roll) * 1.1;
	ALBEDO = gold * gold * body * energy * smoothstep(0.1, 1.0, lit) * (1.0 + beat);
	ALPHA = 1.0;
}
