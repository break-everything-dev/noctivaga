shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_back, fog_disabled, depth_draw_always, shadows_disabled;
// The upper part of the House of Silence: it dissolves, and nobody has ever seen the roof.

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
	ALPHA = 1.0 - vanish;
	if (ALPHA < 0.02) {
		discard;
	}
}
