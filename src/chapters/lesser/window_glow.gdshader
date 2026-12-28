shader_type spatial;
render_mode specular_schlick_ggx;
// The windows of the Lesser Redoubt. Black glass, until the current comes back for a moment and
// they light one after another, each when its turn comes (vertex colour b).

uniform float lit : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.78, 0.46);
uniform float energy = 5.0;

void fragment() {
	float turn = COLOR.b * 0.72;
	float here = smoothstep(turn, turn + 0.22, lit);
	// A lamp that has not burnt for a month stutters before it holds.
	float stutter = step(0.35, fract(sin(floor(TIME * 14.0) + COLOR.b * 91.7) * 437.5));
	here *= mix(stutter, 1.0, smoothstep(turn + 0.1, turn + 0.28, lit));
	ALBEDO = vec3(0.012, 0.014, 0.018);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = lamp * energy * here * mix(0.55, 1.0, fract(COLOR.b * 7.3));
}
