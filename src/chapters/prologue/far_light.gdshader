shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, shadows_disabled, depth_draw_never;
// One lamp, a long way up: a point one cannot miss and the glow the damp air makes of it.

uniform vec4 colour : source_color = vec4(1.0, 0.66, 0.30, 1.0);
// 0 out, 1 burning.
uniform float strength = 1.0;
// Radius of the point itself, as a share of the glow's.
uniform float point = 0.034;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]
	);
}

void fragment() {
	float out_from = length(UV - 0.5) * 2.0;
	float core = smoothstep(point * 1.5, point * 0.6, out_from);
	float near = exp(-out_from * 13.0) * smoothstep(1.0, 0.5, out_from);
	float far = pow(max(1.0 - out_from, 0.0), 3.0);
	ALBEDO = mix(colour.rgb, vec3(1.0, 0.93, 0.80), core) * (core * 5.0 + near * 0.8 + far * 0.055) * strength;
}
