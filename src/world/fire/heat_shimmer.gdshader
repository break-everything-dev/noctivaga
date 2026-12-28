shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Air trembling over a fire. Off on Low, because it copies the screen.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform float strength : hint_range(0.0, 0.05) = 0.007;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 forward = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(forward.z, 0.0, -forward.x);
	VERTEX = centre + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float up = 1.0 - UV.y;
	float edge = smoothstep(1.0, 0.3, abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.15, up) * smoothstep(1.0, 0.35, up);
	vec2 at = vec2(UV.x * 5.0, up * 7.0 - TIME * 2.2);
	vec2 push = vec2(nv_noise2(at) - 0.5, nv_noise2(at + 40.0) - 0.5) * 2.0;
	vec2 offset = push * strength * edge * clamp(6.0 / length(VERTEX), 0.0, 1.0);
	ALBEDO = texture(screen, SCREEN_UV + offset).rgb;
	ALPHA = edge;
}
