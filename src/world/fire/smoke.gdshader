shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
// Lit smoke puffs: they take their colour from the fire below and lose it as they climb.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.30, 0.29, 0.29);
uniform float density : hint_range(0.0, 1.0) = 0.35;
uniform float soft = 0.8;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying float life;
varying float seed;

void vertex() {
	life = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.x;
	float size = length(MODEL_MATRIX[0].xyz);
	vec4 centre = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	MODELVIEW_MATRIX = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), centre);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float form = nv_fbm2(p * 1.7 + seed * 40.0 + vec2(0.0, life * 1.2));
	float shape = smoothstep(0.95, 0.15, length(p) + (form - 0.45) * 0.9);
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	ALBEDO = colour * mix(0.7, 1.2, form);
	BACKLIGHT = colour * 0.8;
	NORMAL = normalize(vec3(p * 0.7, 0.7));
	ALPHA = shape * density * smoothstep(0.0, 0.2, life) * (1.0 - smoothstep(0.45, 1.0, life))
		* smoothstep(0.0, soft, gap) * smoothstep(0.6, 3.0, length(VERTEX));
}
