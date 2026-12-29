shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Lit vapour standing over a fire, a dome or a pit, on a card that turns to the eye.
// Cheap, and the same on every preset.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0, 0.34, 0.12);
uniform float energy : hint_range(0.0, 8.0) = 0.8;
uniform float flicker : hint_range(0.0, 1.0) = 0.3;
uniform float ragged : hint_range(0.0, 1.0) = 0.5;
// How fast it rises. 0 for air that does not move.
uniform float drift = 0.05;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 forward = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(forward.z, 0.0, -forward.x);
	vec3 world = centre + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	POSITION = nv_vast_clip(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(world, 1.0)).xyz);
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = abs(UV.x * 2.0 - 1.0);
	float roll = nv_fbm2(vec2(UV.x * 4.0, up * 3.0 - TIME * drift));
	float body = exp(-across * across * mix(2.2, 5.5, up)) * exp(-up * 3.4) * smoothstep(1.0, 0.75, across) * smoothstep(1.0, 0.7, up);
	body *= mix(1.0, 0.35 + roll * 1.4, ragged);
	float breath = 1.0 - flicker * (0.5 + 0.3 * sin(TIME * 2.3) + 0.2 * sin(TIME * 7.1 + 1.0));
	ALBEDO = colour * body * energy * breath;
	ALPHA = 1.0;
}
