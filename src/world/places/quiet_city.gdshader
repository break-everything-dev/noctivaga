shader_type spatial;
render_mode diffuse_burley, specular_disabled, fog_disabled, shadows_disabled;
// "The constant and never-moving lights of a strange city." No window here ever changes.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

global uniform vec4 nv_haze;
uniform vec3 light : source_color = vec3(0.80, 0.94, 1.0);
uniform float energy = 5.0;
uniform float haze : hint_range(0.0, 1.0) = 0.62;

varying vec3 metres;
varying float seed;
varying vec3 facing;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	metres = VERTEX * size;
	seed = nv_hash12(MODEL_MATRIX[3].xz);
	facing = NORMAL;
	POSITION = nv_vast_clip(PROJECTION_MATRIX, (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec2 wall = abs(facing.x) > 0.5 ? metres.zy : metres.xy;
	vec2 cell = vec2(9.0, 13.0);
	vec2 id = floor(wall / cell);
	vec2 inside = abs(fract(wall / cell) - 0.5) * 2.0;
	vec2 soft = clamp(fwidth(wall) / cell * 1.6, vec2(0.02), vec2(1.0));
	vec2 edge = smoothstep(vec2(0.42) + soft, vec2(0.42) - soft, inside);
	float on = step(nv_hash13(vec3(id, seed * 91.0)), 0.22);
	float pane = edge.x * edge.y * on * (1.0 - step(0.5, abs(facing.y)));
	pane = mix(pane, 0.05, smoothstep(0.7, 1.4, max(soft.x, soft.y)));
	ALBEDO = vec3(0.045) * (1.0 - haze);
	EMISSION = light * pane * energy + nv_haze.rgb * haze * 0.75;
}
