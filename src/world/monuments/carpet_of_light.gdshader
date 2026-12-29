shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
// Lamplight that lies down the steps and along the path. A box over the path; whatever ground
// is inside it is lit, so it follows every fall of the hill. Perfectly still.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 light : source_color = vec3(1.0, 0.70, 0.37);
uniform float energy = 0.55;
// Half widths at the door and at the far end, and the length, in metres.
uniform vec3 shape = vec3(0.75, 3.2, 44.0);
uniform float regard : hint_range(0.0, 1.0) = 0.0;

varying mat4 to_local;

void vertex() {
	to_local = inverse(MODEL_MATRIX);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 at = (to_local * INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	// The door is at z 0 and the path runs to -z.
	float along = -at.z / shape.z;
	float half_width = mix(shape.x, shape.y, along);
	float edge = smoothstep(half_width, half_width * mix(0.86, 0.35, along), abs(at.x));
	float fade = pow(max(1.0 - along, 0.0), 1.6) * smoothstep(-0.02, 0.0, along) * step(along, 1.0);
	float low = smoothstep(2.4, 0.4, at.y);
	ALBEDO = light * edge * fade * low * energy * mix(1.0, 1.8, regard);
	ALPHA = 1.0;
}
