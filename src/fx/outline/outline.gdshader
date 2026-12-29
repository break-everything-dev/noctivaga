shader_type spatial;
// A pale edge around dark creatures that are near, so that black hide reads against black ground.
// Light of its own and not of the scene: it has to work on every preset and in every place.
render_mode blend_add, unshaded, shadows_disabled, depth_draw_never;

uniform vec3 colour : source_color = vec3(0.60, 0.74, 0.88);
uniform float sharpness = 2.4;
instance uniform float strength = 0.0;

void fragment() {
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = colour;
	ALPHA = pow(edge, sharpness) * strength;
}
