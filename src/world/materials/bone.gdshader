shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Old bone: pale, pitted, darker where it meets the ash.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.62, 0.60, 0.55);

varying vec3 local_pos;
varying float above_ground;

void vertex() {
	local_pos = VERTEX;
	above_ground = (MODEL_MATRIX * vec4(VERTEX, 0.0)).y;
}

void fragment() {
	float pit = nv_fbm3(local_pos * 14.0);
	float stain = nv_fbm3(local_pos * 3.1 + 5.0);
	vec3 colour = pale * pale * mix(0.35, 1.1, smoothstep(0.25, 0.7, pit)) * mix(0.6, 1.1, stain);
	ALBEDO = mix(ASH_TINT * 0.8, colour, smoothstep(0.0, 0.22, above_ground)) * mix(0.5, 1.0, COLOR.r);
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
