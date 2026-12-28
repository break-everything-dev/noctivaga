shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Cold crystal and other faintly shining growths. Vertex alpha runs from root to tip.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 body : source_color = vec3(0.10, 0.12, 0.15);
uniform vec3 glow : source_color = vec3(0.35, 0.62, 0.85);
uniform float energy : hint_range(0.0, 8.0) = 0.5;

varying float seed;

void vertex() {
	seed = nv_hash12(MODEL_MATRIX[3].xz);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float breath = 0.75 + 0.25 * sin(TIME * 0.5 + seed * 30.0 + COLOR.b * 9.0);
	ALBEDO = body;
	EMISSION = glow * energy * breath * (0.12 + COLOR.a * COLOR.a * 0.8 + rim * 0.5);
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
}
