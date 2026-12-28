shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Scanned rocks. One packed texture each (r luminance, gb normal, a roughness x occlusion).
// Ash settles on whatever faces the sky, in the same grey as the terrain ash.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform sampler2D packed_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.30, 0.295, 0.30);
uniform float dust : hint_range(0.0, 1.0) = 0.7;
uniform float wet : hint_range(0.0, 1.0) = 0.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float ground_shade : hint_range(0.0, 1.0) = 0.5;

varying vec3 world_pos;
varying float above_ground;
varying float shade;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	above_ground = world_pos.y - MODEL_MATRIX[3].y;
	shade = mix(0.72, 1.25, nv_hash12(MODEL_MATRIX[3].xz));
}

void fragment() {
	vec4 texel = texture(packed_map, UV);
	vec2 n = texel.gb * 2.0 - 1.0;
	vec3 bump = vec3(n, sqrt(max(1.0 - dot(n, n), 0.05)));
	bump.xy *= normal_strength;
	vec3 view_normal = normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * bump.z);
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(view_normal, 0.0)).xyz;

	vec3 colour = tint * tint * 4.0 * mix(0.25, 1.0, texel.r) * texel.r * shade;
	float grain = nv_noise2(world_pos.xz * 3.1) * 0.6 + nv_noise2(world_pos.xz * 11.0) * 0.4;
	float settled = smoothstep(0.52, 0.86, world_normal.y + (grain - 0.5) * 0.5 + (texel.a - 0.5) * 0.2) * dust;
	colour = mix(colour, ASH_TINT * mix(0.8, 1.3, grain), settled);
	colour *= mix(1.0 - ground_shade, 1.0, smoothstep(-0.05, 0.55, above_ground + grain * 0.25));
	colour *= mix(1.0, 0.45, wet);

	ALBEDO = colour;
	NORMAL = normalize(mix(view_normal, NORMAL, settled * 0.5));
	ROUGHNESS = mix(mix(0.55, 1.0, texel.a), 0.25, wet);
	SPECULAR = mix(0.35, 0.15, settled);
	AO = mix(0.55, 1.0, texel.a);
	AO_LIGHT_AFFECT = 0.2;
}
