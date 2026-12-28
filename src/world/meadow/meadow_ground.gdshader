shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// Ground under the meadow: turf and a worn footpath, turning to the ash of the Night Land.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/meadow/meadow_common.gdshaderinc"

uniform sampler2D height_map : filter_nearest, repeat_disable;
uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D control_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D control_b : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray layers_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray layers_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 region_origin = vec2(0.0);
uniform vec2 region_cells = vec2(256.0);
uniform vec3 turf : source_color = vec3(0.23, 0.29, 0.085);
uniform vec3 turf_dry : source_color = vec3(0.33, 0.335, 0.135);
uniform vec3 earth : source_color = vec3(0.33, 0.30, 0.19);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 texel = clamp(ivec2(round(world_pos.xz - region_origin)), ivec2(0), ivec2(region_cells));
	world_pos.y = texelFetch(height_map, texel, 0).r;
	vec2 slope = textureLod(shape_map, (world_pos.xz - region_origin + 0.5) / (region_cells + 1.0), 0.0).rg * 2.0 - 1.0;
	NORMAL = vec3(slope.x, sqrt(max(1.0 - dot(slope, slope), 0.02)), slope.y);
	world_pos.y -= COLOR.r * 3.0;
	VERTEX.y = world_pos.y - MODEL_MATRIX[3].y;
}

void fragment() {
	vec2 uv = (world_pos.xz - region_origin + 0.5) / (region_cells + 1.0);
	vec4 shape = texture(shape_map, uv);
	vec2 slope = shape.rg * 2.0 - 1.0;
	float patches = nv_noise2(world_pos.xz * 0.11) * 0.65 + nv_noise2(world_pos.xz * 0.5 + 7.0) * 0.35;
	float fine = nv_noise2(world_pos.xz * 9.0) * 0.5 + nv_noise2(world_pos.xz * 31.0) * 0.5;
	vec4 soil = texture(layers_albedo, vec3(world_pos.xz / 2.7, 3.0));
	vec4 ash = texture(layers_albedo, vec3(world_pos.xz / 3.1, 0.0));
	// A path that few use: the turf is shorter and paler there, and hardly ever bare.
	float path = smoothstep(0.45, 0.95, shape.a + (fine - 0.5) * 0.5) * 0.42;
	vec3 green = mix(turf, turf_dry, smoothstep(0.35, 0.85, patches)) * mix(0.45, 1.15, fine);
	green = nv_age_colour(green * green * 2.4, turf_dry * turf_dry * 0.9, 0.35);
	vec3 brown = earth * earth * mix(0.55, 1.6, soil.g * 3.2);
	vec3 colour = mix(green, brown, path);
	ALBEDO = mix(colour, ash.rgb * mix(0.7, 1.2, patches), nv_ashen(0.4));
	vec2 n = texture(layers_normal, vec3(world_pos.xz / 2.7, 3.0)).rg * 2.0 - 1.0;
	vec3 normal = normalize(vec3(slope.x + n.x * 0.5, 1.0, slope.y - n.y * 0.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ROUGHNESS = 1.0;
	AO = shape.b;
}
