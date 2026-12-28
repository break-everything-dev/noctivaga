shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
// Drifting ash. Lit, so that a flake is only seen where there is light to see it by.

uniform vec3 colour : source_color = vec3(0.55, 0.54, 0.53);
uniform float own_light = 0.02;

void vertex() {
	// Billboard that keeps the particle's spin and size.
	mat4 view = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = view * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float turn = INSTANCE_CUSTOM.x * 6.0;
	VERTEX.xy = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float shape = 1.0 - smoothstep(0.45, 1.0, length(p * vec2(1.0, 1.7)) + 0.25 * sin(p.x * 5.0));
	float eye = length(VERTEX);
	ALBEDO = colour;
	BACKLIGHT = colour;
	EMISSION = colour * own_light;
	ALPHA = shape * COLOR.a * smoothstep(0.4, 1.6, eye) * (1.0 - smoothstep(14.0, 22.0, eye));
}
