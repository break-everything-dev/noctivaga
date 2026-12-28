shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The hide of the thing that sleeps in the great hall. It lifts with the breath (vertex colour g).

#include "res://src/world/materials/night_common.gdshaderinc"

uniform sampler2DArray layers_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray layers_normal : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float breath : hint_range(0.0, 1.0) = 0.0;
instance uniform float stir : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.36, 0.33, 0.35);

varying vec3 local;
varying vec3 local_normal;

void vertex() {
	local = VERTEX;
	local_normal = NORMAL;
	float swell = breath * COLOR.g * 0.85;
	float shiver = stir * sin(TIME * 23.0 + VERTEX.x * 3.0) * 0.03 * COLOR.g;
	VERTEX += NORMAL * vec3(0.5, 1.0, 0.7) * (swell + shiver);
}

void fragment() {
	vec3 weight = pow(abs(normalize(local_normal)), vec3(4.0));
	weight /= weight.x + weight.y + weight.z;
	vec3 at = local / 3.2;
	vec3 skin = texture(layers_albedo, vec3(at.zy, 5.0)).rgb * weight.x
		+ texture(layers_albedo, vec3(at.xz, 5.0)).rgb * weight.y
		+ texture(layers_albedo, vec3(at.xy, 5.0)).rgb * weight.z;
	vec2 bumps = texture(layers_normal, vec3(at.zy * 1.4, 5.0)).rg * weight.x
		+ texture(layers_normal, vec3(at.xz * 1.4, 5.0)).rg * weight.y
		+ texture(layers_normal, vec3(at.xy * 1.4, 5.0)).rg * weight.z;
	float dust = smoothstep(0.7, 0.95, local_normal.y + nv_noise2(local.xz * 1.8) * 0.25) * 0.5;
	ALBEDO = mix(skin * tint * 1.6, ASH_TINT, dust) * mix(0.35, 1.0, COLOR.r);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bumps.x * 2.0 - 1.0, 0.0, bumps.y * 2.0 - 1.0, 0.0)).xyz * 0.5);
	ROUGHNESS = mix(0.46, 0.9, dust);
	SPECULAR = 0.45;
	RIM = 0.25;
	AO = COLOR.r;
}
