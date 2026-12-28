shader_type spatial;
render_mode diffuse_burley, specular_disabled, shadows_disabled, cull_disabled;
// Fields, hedgerows and copses beyond the meadow, drawn on low hills.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/meadow/meadow_common.gdshaderinc"

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Tree lines stand up a little from the fields they divide.
	vec2 at = world_pos.xz;
	vec2 grid = mat2(vec2(0.95, 0.31), vec2(-0.31, 0.95)) * at / 170.0 + nv_noise2(at * 0.004) * 0.7;
	vec2 rim = abs(fract(grid) - 0.5);
	float away = smoothstep(150.0, 260.0, length(at));
	VERTEX.y += smoothstep(0.46, 0.5, max(rim.x, rim.y)) * 9.0 * away;
}

void fragment() {
	vec2 at = world_pos.xz;
	vec2 grid = mat2(vec2(0.95, 0.31), vec2(-0.31, 0.95)) * at / 170.0 + nv_noise2(at * 0.004) * 0.7;
	vec2 rim = abs(fract(grid) - 0.5);
	float line = smoothstep(0.455, 0.475, max(rim.x, rim.y) + (nv_noise2(at * 0.06) - 0.5) * 0.02);
	float crop = nv_hash12(floor(grid));
	vec3 field = mix(vec3(0.10, 0.13, 0.03), vec3(0.24, 0.19, 0.06), crop) * mix(0.7, 1.15, nv_noise2(at * 0.03));
	vec3 trees = vec3(0.022, 0.034, 0.013);
	vec3 living = mix(field, trees, line);
	ALBEDO = nv_age_colour(living, mix(vec3(0.20, 0.12, 0.05), vec3(0.03, 0.015, 0.01), line), 0.3);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
