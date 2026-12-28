shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Sparks and embers: a hot point drawn out along its own flight.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform float energy : hint_range(0.0, 30.0) = 9.0;
uniform float stretch : hint_range(0.0, 8.0) = 0.0;

varying float life;
varying float twinkle;

void vertex() {
	life = INSTANCE_CUSTOM.y;
	twinkle = INSTANCE_CUSTOM.z;
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	MODELVIEW_MATRIX = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), centre);
	VERTEX.y *= 1.0 + stretch;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float core = max(1.0 - length(p), 0.0);
	core *= core;
	float cooling = 1.0 - life;
	float glint = 0.6 + 0.4 * sin(TIME * 23.0 + twinkle * 90.0);
	ALBEDO = nv_fire(0.25 + cooling * 0.6) * energy * glint;
	ALPHA = core * smoothstep(0.0, 0.08, life) * smoothstep(0.0, 0.35, cooling) * COLOR.a;
}
