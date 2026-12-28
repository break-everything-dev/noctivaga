shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// One sheet of the Great Gas Fountain, on an upright card that turns to the eye. Gas under
// pressure: a hard blue throat, then rolling folds, then rags that tear off and burn alone.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform float energy : hint_range(0.0, 20.0) = 3.0;
uniform float speed = 0.55;
uniform float spread : hint_range(0.0, 1.0) = 0.5;
uniform float soft = 6.0;
instance uniform float height : hint_range(0.0, 1.5) = 1.0;
instance uniform float seed = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 to_eye = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 forward = normalize(vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0));
	vec3 side = vec3(forward.z, 0.0, -forward.x);
	VERTEX = centre + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz) * height, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = UV.x * 2.0 - 1.0;
	float climb = TIME * speed + seed * 7.3;
	// The whole column leans and snakes; the higher, the more.
	float snake = (nv_noise2(vec2(up * 1.7 - climb * 0.8, seed)) - 0.5) * 1.5 * up
		+ (nv_noise2(vec2(up * 5.0 - climb * 2.2, seed + 9.0)) - 0.5) * 0.55 * sqrt(up);
	float x = across - snake * spread;
	float girth = mix(0.16, 0.62, smoothstep(0.0, 0.38, up)) * mix(1.0, 0.42, smoothstep(0.35, 1.0, up));
	float folds = nv_fbm2(vec2(x * 3.2 + seed * 3.0, up * 4.6 - climb * 2.6));
	float tatters = nv_fbm2(vec2(x * 6.5 - seed, up * 8.0 - climb * 4.1) + folds * 1.4);
	float field = 1.0 - abs(x) / girth;
	// Low down pressure holds it together; aloft the noise wins and the flame comes apart.
	float torn = field + (folds - 0.47) * mix(0.5, 2.6, up) + (tatters - 0.47) * mix(0.2, 2.2, up) - up * up * 0.75;
	float body = smoothstep(0.02, 0.50, torn) * smoothstep(0.0, 0.03, up) * smoothstep(1.0, 0.93, up) * smoothstep(1.0, 0.85, abs(across));
	float depth_in = smoothstep(0.35, 1.5, torn);
	vec3 rim = vec3(0.05, 0.13, 0.75);
	vec3 fold = vec3(0.10, 0.42, 1.0);
	vec3 heart = vec3(0.62, 0.86, 1.0);
	vec3 colour = mix(rim, fold, smoothstep(0.10, 0.75, body)) * mix(0.55, 1.25, folds * 1.6);
	colour = mix(colour, heart, depth_in * (1.0 - smoothstep(0.10, 0.72, up)) * 0.85);
	// Here and there it burns a breath of violet and orange, where the rags have air.
	colour += vec3(0.55, 0.22, 0.10) * smoothstep(0.55, 0.95, up) * smoothstep(0.45, 0.70, tatters) * 0.35;
	float scene_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	ALBEDO = colour * body * energy;
	ALPHA = smoothstep(0.0, soft, gap);
}
