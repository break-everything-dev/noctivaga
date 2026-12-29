shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled, fog_disabled;
// The lower part of the House of Silence: solid.

#include "res://src/world/monuments/house.gdshaderinc"

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	local_ray = VERTEX - (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
}

void fragment() {
	vec3 colour;
	vec3 glow;
	float vanish;
	shade(UV, COLOR, length(VERTEX), colour, glow, vanish);
	ALBEDO = colour;
	EMISSION = glow;
	ROUGHNESS = 0.95;
}
