shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// One beat of the Word in the vapour: a ring that runs out from the stone and thins. It turns to
// the eye, and a second, fainter one follows it.

uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float weight : hint_range(0.0, 1.0) = 1.0;
uniform vec3 colour : source_color = vec3(1.0, 0.93, 0.78);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float ring_at(float distance_out, float radius, float thick) {
	return exp(-pow((distance_out - radius) / thick, 2.0));
}

void fragment() {
	float out_there = length(UV - 0.5) * 2.0;
	float run = 1.0 - pow(1.0 - age, 2.4);
	float thick = mix(0.014, 0.034, weight) * mix(0.7, 1.7, run);
	float line = ring_at(out_there, run * 0.95, thick) + 0.35 * ring_at(out_there, run * 0.72, thick * 0.8);
	float fade = (1.0 - smoothstep(0.35, 1.0, age)) * (1.0 - smoothstep(0.86, 1.0, out_there));
	ALBEDO = colour * mix(0.8, 2.2, weight);
	ALPHA = clamp(line * fade, 0.0, 1.0);
}
